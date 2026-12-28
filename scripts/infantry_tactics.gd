extends RefCounted
## Ordens temporárias dos fuzileiros. Patrulha, visão e tiro continuam a cargo de Enemy.
enum Order { NONE, FLANK, ENCIRCLE, AMBUSH, RETREAT }

const WING := 12.0
const RADIO_RANGE := 70.0
const RETREAT_GAP := 14.0
const GRENADE_GAP := 10.0

var order := Order.NONE
var _remaining := 0.0
var _side := Vector3.ZERO
var _front := Vector3.ZERO
var _contact := Vector3.ZERO
var _retreat_cd := 0.0
var _assessment := 0.0
var _sent_request := false
var _grenade_cd := 0.0
var _has_grenade := true
var _cover_time := 0.0
var _grenade_target := Vector3.INF


func on_maneuver() -> bool:
	return order != Order.NONE


func retreating() -> bool:
	return order == Order.RETREAT


func cancel() -> void:
	order = Order.NONE


## Um único eixo para os dois flancos. Os extremos da formação não cruzam entre si.
func coordinate(leader: Enemy) -> void:
	var axis := leader.global_position - leader._last_seen
	axis.y = 0.0
	if axis.length() < 4.0:
		return
	axis = axis.normalized()
	var side := axis.cross(Vector3.UP)
	var team: Array[Enemy] = []
	for e: Enemy in leader.get_tree().get_nodes_in_group("enemies"):
		if e.kind != Enemy.Kind.SOLDIER or e.stationary or e.post or e._flee_t > 0.0 \
				or e.global_position.distance_to(leader.global_position) > Enemy.SHOUT_RANGE:
			continue
		# Os gritos seguintes não devem inverter os lados ou reiniciar a manobra.
		if e.tactics.on_maneuver() and not e.tactics.retreating():
			return
		if not e.tactics.retreating() and e.state in [Enemy.State.SEARCH, Enemy.State.COMBAT]:
			team.append(e)
	if team.size() < 2:
		return
	team.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.global_position.dot(side) < b.global_position.dot(side))
	team.front().tactics.flank(team.front(), leader._last_seen, axis, -side)
	team.back().tactics.flank(team.back(), leader._last_seen, axis, side)


func flank(e: Enemy, target: Vector3, axis: Vector3, side: Vector3) -> void:
	_front = axis
	_side = side
	_contact = target
	# Primeiro abre para o lado, sem cortar pelo centro da posição do jogador.
	_move(e, Order.FLANK, target + side * WING + axis * 7.0, 9.0)


func _move(e: Enemy, next: Order, point: Vector3, duration: float) -> void:
	order = next
	_remaining = duration
	e._go(NavigationServer3D.map_get_closest_point(e.get_world_3d().navigation_map, point))


func think(e: Enemy, step: float) -> void:
	_retreat_cd -= step
	_grenade_cd -= step
	_assessment -= step
	if e._flee_t > 0.0 or e.player.vehicle or not e.player.alive \
			or e.state not in [Enemy.State.SEARCH, Enemy.State.COMBAT]:
		cancel()
		_grenade_target = Vector3.INF
		_cover_time = 0.0
		return
	if e.state == Enemy.State.COMBAT:
		if _assessment <= 0.0 and _retreat_cd <= 0.0 and e._shout_t <= 0.0:
			_assessment = 0.6
			if _outmatched(e):
				_retreat(e)
		if not retreating():
			_check_cover(e, step)
	else:
		_cover_time = 0.0
		_grenade_target = Vector3.INF
	if not on_maneuver():
		return
	_remaining -= step
	if _remaining <= 0.0 or (not retreating() and e.sees_player() \
			and (order == Order.AMBUSH or e._last_seen.distance_to(_contact) > WING)):
		cancel()
		e._move_cd = 0.0
		if e.state == Enemy.State.SEARCH:
			e._go(e._last_seen)
		return
	if retreating() or order == Order.AMBUSH or not e._agent.is_navigation_finished():
		return
	if order == Order.FLANK and e.sees_player():
		_move(e, Order.ENCIRCLE, e._last_seen + _side * WING - _front * 6.0, 8.0)
	elif not e._sees:
		# Sem contato, os dois vigiam saídas opostas em vez de correr até o mesmo ponto.
		_move(e, Order.AMBUSH, _ambush_point(e), 7.0)
	else:
		cancel()
		e._move_cd = 0.0


func _ambush_point(e: Enemy) -> Vector3:
	var best := e.global_position
	var score := -INF
	for offset in [-4.0, 0.0, 4.0, 8.0]:
		var guess: Vector3 = _contact + _side * WING + _front * offset
		var p := NavigationServer3D.map_get_closest_point(e.get_world_3d().navigation_map, guess)
		var eye := p + Vector3.UP * 1.62
		# Escondido do centro, mas com vista para a passagem deste lado.
		var value := -p.distance_to(e.global_position)
		if not e._clear_line(eye, _contact + Vector3.UP * 1.62):
			value += 10.0
		if e._clear_line(eye, _contact + _side * 5.0 + Vector3.UP):
			value += 15.0
		if value > score:
			best = p
			score = value
	return best


func _outmatched(e: Enemy) -> bool:
	if e.health <= 35.0:
		return true
	var threats := 1 if e._player_visible else 0
	for member: SquadMember in e.get_tree().get_nodes_in_group("squad"):
		if member.exposed > 0.0 and e.global_position.distance_to(member.global_position) < 32.0 \
				and e._clear_line(e._eye_pos(), member.chest()):
			threats += 1
	if threats < 2:
		return false
	for ally: Enemy in e.get_tree().get_nodes_in_group("enemies"):
		if ally != e and ally.state == Enemy.State.COMBAT and not ally.tactics.retreating() \
				and ally.global_position.distance_to(e.global_position) < 20.0:
			threats -= 1
	return threats >= 2


func _retreat(e: Enemy) -> void:
	_retreat_cd = RETREAT_GAP
	_cover_time = 0.0
	_grenade_target = Vector3.INF
	var away := e.global_position - e._last_seen
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else e.global_basis.z
	var best := e.global_position
	var score := 0.0
	for i in range(-3, 4):
		var guess := e.global_position + away.rotated(Vector3.UP, i * 0.4) * 12.0
		var p := NavigationServer3D.map_get_closest_point(e.get_world_3d().navigation_map, guess)
		var gain := p.distance_to(e._last_seen) - e.global_position.distance_to(e._last_seen)
		if gain < 2.0:
			continue
		if not e._clear_line(p + Vector3.UP * 1.62, e._last_seen + Vector3.UP * 1.62):
			gain += 15.0
		if gain > score:
			score = gain
			best = p
	if score > 0.0:
		_move(e, Order.RETREAT, best, 3.5)
	_request_support(e)


## Um pedido por soldado. Só o oficial pode trazer tropas de fora do mapa.
func _request_support(e: Enemy) -> void:
	if _sent_request:
		return
	var reserves: Array[Enemy] = []
	for ally: Enemy in e.get_tree().get_nodes_in_group("enemies"):
		if ally.kind == Enemy.Kind.SOLDIER and not ally.stationary and ally.state == Enemy.State.PATROL \
				and ally.global_position.distance_to(e.global_position) <= RADIO_RANGE:
			reserves.append(ally)
	if reserves.is_empty():
		return
	_sent_request = true
	Voices.root.say(e, Voices.Line.RADIO)
	Sfx.play_at("beep", e.mouth(), 0.0, 60.0)
	reserves.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.global_position.distance_squared_to(e.global_position) < b.global_position.distance_squared_to(e.global_position))
	for i in mini(2, reserves.size()):
		reserves[i].warned(e._last_seen)


func _check_cover(e: Enemy, step: float) -> void:
	if not _has_grenade or _grenade_cd > 0.0 or e._opponent:
		_cover_time = 0.0
		_grenade_target = Vector3.INF
		return
	if e.sees_player():
		_grenade_target = e.player.global_position
		if e._clear_line(e._eye_pos(), e.player.chest()):
			_cover_time = 0.0
			return
	if not _grenade_target.is_finite():
		return
	_cover_time += step
	if _cover_time < 1.1:
		return
	_cover_time = 0.0
	var distance := e.global_position.distance_to(_grenade_target)
	if distance < 11.0 or distance > 26.0:
		return
	# Perder o alvo em campo aberto não basta. Procura proteção onde ele foi visto.
	var chest := _grenade_target + Vector3.UP * 0.9
	var lateral := e._eye_pos().direction_to(chest).cross(Vector3.UP) * 1.8
	if e._clear_line(e._eye_pos(), chest) and e._clear_line(e._eye_pos(), chest + lateral) \
			and e._clear_line(e._eye_pos(), chest - lateral):
		return
	var allies := e.get_tree().get_nodes_in_group("enemies")
	for ally: Enemy in allies:
		if ally.global_position.distance_to(_grenade_target) < Grenade.RADIUS + 2.0:
			return
	if not Grenade.throw_at(e, _grenade_target):
		return
	_has_grenade = false
	e._firing = false
	e._shot_cd = maxf(e._shot_cd, 0.85)
	for ally: Enemy in allies:
		ally.tactics._grenade_cd = GRENADE_GAP
