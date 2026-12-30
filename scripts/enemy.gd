class_name Enemy
extends CharacterBody3D
## Inimigo de infantaria: patrulha, investiga barulhos, combate, se reposiciona e foge de granadas.
## `kind` diz qual tipo de soldado é; cada um muda a vida, o ritmo e o jeito de atacar.

signal died(enemy: Enemy)
signal alarm_raised(enemy: Enemy)
## O oficial começou a transmitir e, se ninguém impedir, termina o pedido.
signal call_started(enemy: Enemy)
signal call_finished(enemy: Enemy)

enum State { PATROL, SEARCH, COMBAT, DEAD, CALL }
enum Kind {
	SOLDIER,
	## Lança-foguete: a ameaça da infantaria contra o tanque.
	ROCKET,
	## Atirador de elite: alcance longo e um tiro forte, avisado pelo laser.
	SNIPER,
	## Blindado pesado: lento, protegido pela frente, com metralhadora.
	HEAVY,
	## Oficial: pede reforços pelo rádio quando há combate por perto.
	OFFICER,
}

const SIGHT := 58.0
const FOV_COS := 0.42 # cerca de 130 graus no total
const PATROL_SPEED := 1.6
const RUN_SPEED := 4.0
const FLEE_SPEED := 5.2
const DAMAGE := 6.0
const SPREAD := 0.042
const HEAD_Y := 1.46
## De quanto em quanto tempo o reforço atualiza onde acha que o jogador está.
const TRACK_TIME := 5.0
const ROCKET_SPEED := 45.0
const ROCKET_DAMAGE := 80.0
## Distância em que sai da frente do tanque.
const TANK_FEAR := 12.0

## Alcance do atirador de elite depois do alarme; em patrulha, ele vê como os outros.
const SNIPER_SIGHT := 110.0
const SNIPER_DAMAGE := 34.0
## Tempo entre o laser aparecer e o tiro.
const AIM_TIME := 2.0
## No fim da mira o ponto fica travado: quem se mexe nesse instante escapa.
const AIM_LOCK := 0.25
## Velocidade com que a mira persegue o jogador; menor que a de quem anda.
const AIM_SPEED := 3.2

const HEAVY_HEALTH := 220.0
## Parte do dano que passa pela placa da frente.
const PLATE := 0.5
const HEAVY_SPREAD := 0.055
## Giro lento, em radianos por segundo: dá para contornar.
const HEAVY_TURN := 1.3

const CALL_TIME := 7.0
## Intervalo entre um pedido de reforços e o próximo.
const CALL_GAP := 40.0
const CALLS := 2
## Distância em que o oficial fica sabendo de um combate.
const ALARM_RANGE := 40.0
## Mais longe que isto, o jogador ainda não é problema do oficial.
const CALL_REACH := 70.0

## Entre ver o jogador e gritar; quem morre antes disso não avisa ninguém.
const SHOUT_DELAY := 0.8
## Até onde os companheiros escutam o grito.
const SHOUT_RANGE := 30.0
## Barulho que se ouve de mais longe que isto é tiro ou explosão, e não um passo.
const LOUD := 50.0

## Com alguém a pé mais perto que isto, a guarnição larga o canhão e pega o fuzil.
const POST_FEAR := 14.0
## Distância em que o soldado que volta assume o lugar dele no canhão.
const POST_REACH := 1.6

var player: Player
var health := 100.0
var state := State.PATROL
var stationary := false
## Reforço: já chega procurando o jogador e não desiste.
var hunter := false
var kind := Kind.SOLDIER
var route: Array = []
## 0 = não notou o jogador, 1 = confirmou a ameaça.
var awareness := 0.0
## Alcance visual contra infantaria. Ruídos e veículos não dependem da luz.
var sight_factor := 1.0
## Mira do atirador de elite, de 0 a 1; em 1 ele dispara.
var aiming := 0.0
## Pedido de reforços do oficial, de 0 a 1.
var call := 0.0
## Tom da voz: cada soldado tem o seu.
var voice := randf_range(0.9, 1.06)
## Canhão de cuja guarnição ele faz parte, e se está agora operando-o.
var post: CrewedGun
var manning := false

var _agent: NavigationAgent3D
var _home := Vector3.ZERO
var _home_yaw := 0.0
var _route_i := 0
var _wait := 0.0
var _last_seen := Vector3.ZERO
var _lost_time := 0.0
var _sees := false
var _player_visible := false
var _opponent: SquadMember
var _flee_t := 0.0
var _track_cd := 0.0
var _think := 0.0
var _burst := 0
var _firing := false
var _shot_cd := 0.0
var _move_cd := 0.0
var _face := 0.0
var _run := RUN_SPEED
var _aim_at := Vector3.ZERO
var _laser: MeshInstance3D
var _glint: MeshInstance3D
var _calls := CALLS
var _call_cd := 0.0
var _run_left := 0.0
var _announced := false
var _shout_t := 0.0
var _model: SoldierBody
var _arms: Node3D
var _muzzle: Marker3D
var tactics := preload("res://scripts/infantry_tactics.gd").new()


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = Game.LAYER_ENEMY
	collision_mask = Game.LAYER_WORLD
	floor_snap_length = 0.4
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.8
	Kit.collider(self, cap, Vector3(0, 0.9, 0))
	_agent = NavigationAgent3D.new()
	# Nos declives a malha pode ficar mais de 60 cm acima dos pés.
	_agent.path_desired_distance = 1.0
	_agent.target_desired_distance = 1.0
	add_child(_agent)
	_build_model()
	if manning:
		_model.sling(true)
	if kind == Kind.HEAVY:
		health = HEAVY_HEALTH
		_run = 2.6
		voice = 0.8
	elif kind == Kind.SNIPER:
		_build_sight()
	elif kind == Kind.OFFICER:
		voice = 0.95
	_home = global_position
	_home_yaw = rotation.y
	_face = rotation.y
	_think = randf() * 0.15
	if hunter:
		state = State.SEARCH


func is_alive() -> bool:
	return state != State.DEAD


## Até o primeiro grito ainda dá para derrubar a sentinela em silêncio.
func raised_alarm() -> bool:
	return state == State.CALL or (state == State.COMBAT and _shout_t <= 0.0)


func sees_player() -> bool:
	return _sees and _opponent == null


func mouth() -> Vector3:
	return global_position + Vector3(0, 1.6, 0)


## Como a legenda chama quem fala.
func title() -> String:
	match kind:
		Kind.SNIPER:
			return "Atirador"
		Kind.HEAVY:
			return "Blindado"
		Kind.OFFICER:
			return "Oficial"
	return "Soldado"


func is_head(point: Vector3) -> bool:
	return point.y - global_position.y > HEAD_Y * _model.scale.y


## A placa do blindado cobre o corpo pela frente; a cabeça, os lados e as costas ficam expostos.
func is_plated(from: Vector3, head := false) -> bool:
	if kind != Kind.HEAVY or head:
		return false
	var to := from - global_position
	to.y = 0.0
	return -global_basis.z.dot(to.normalized()) > 0.25


func take_damage(amount: float, from: Vector3, head := false) -> void:
	if state == State.DEAD:
		return
	health -= amount * (PLATE if is_plated(from, head) else 1.0)
	if health <= 0.0:
		_die()
		return
	_enter_combat(from)
	if manning:
		post.damaged.emit(from)
	# O blindado não se abala; os outros perdem a mira ou recomeçam a chamada.
	if kind == Kind.HEAVY:
		return
	aiming = 0.0
	call = 0.0
	_shot_cd = maxf(_shot_cd, 0.35)


## Chamado em grupo quando alguém faz barulho.
func hear(pos: Vector3, radius: float) -> void:
	if global_position.distance_to(pos) > radius:
		return
	if state == State.PATROL:
		Voices.root.say(self, Voices.Line.ALARM if radius >= LOUD else Voices.Line.NOISE)
	warned(pos)


## Fica sabendo que há alguém perto de `pos` e vai procurar.
func warned(pos: Vector3) -> void:
	if state == State.DEAD or state == State.COMBAT or state == State.CALL:
		return
	if state == State.PATROL:
		tactics.cancel()
	elif tactics.on_maneuver():
		return
	# Quanto mais longe, menos precisa é a noção de onde veio o som.
	var error := global_position.distance_to(pos) * 0.15
	_last_seen = pos + Vector3(randf_range(-error, error), 0, randf_range(-error, error))
	awareness = maxf(awareness, 0.4)
	if state != State.SEARCH:
		state = State.SEARCH
		_wait = randf_range(5.0, 9.0)
		_go(_last_seen)


## Chamado em grupo quando uma granada cai. Nem todos percebem a tempo.
func flee_grenade(pos: Vector3) -> void:
	if state == State.DEAD or kind == Kind.HEAVY \
			or global_position.distance_to(pos) > Grenade.RADIUS or randf() < 0.35:
		return
	Voices.root.say(self, Voices.Line.GRENADE)
	_flee(pos)


func _flee(pos: Vector3) -> void:
	if stationary:
		return
	tactics.cancel()
	var away := global_position - pos
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.RIGHT
	_flee_t = 1.8
	_firing = false
	_go(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, pos + away * 11.0))


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_think -= delta
	if _think <= 0.0:
		_think = 0.12
		_look(0.12)
		if kind == Kind.OFFICER:
			_check_alarm()
		elif kind == Kind.SOLDIER and not stationary and not manning:
			tactics.think(self, 0.12)
	_call_cd = maxf(_call_cd - delta, 0.0)
	if _shout_t > 0.0:
		_shout_t -= delta
		if _shout_t <= 0.0:
			_shout()
	if post:
		_check_post()
		if manning:
			_serve(delta)
			return

	var dir := Vector3.ZERO
	var speed := PATROL_SPEED if state == State.PATROL else _run
	if _flee_t > 0.0:
		_flee_t -= delta
		dir = _follow()
		speed = FLEE_SPEED
	elif tactics.retreating():
		_firing = false
		dir = _follow()
		speed = FLEE_SPEED
	elif post and (state != State.COMBAT or (player.vehicle and not _opponent)):
		dir = _return_to_post(delta)
		speed = _run
	else:
		match state:
			State.PATROL:
				dir = _patrol(delta)
			State.SEARCH:
				dir = _search(delta)
			State.COMBAT:
				dir = _combat(delta)
			State.CALL:
				dir = _call_backup(delta)
	if state != State.COMBAT or _flee_t > 0.0:
		aiming = 0.0

	velocity.x = move_toward(velocity.x, dir.x * speed, 18.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, 18.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 13.0 * delta
	move_and_slide()
	if kind == Kind.HEAVY:
		rotation.y = rotate_toward(rotation.y, _face, HEAVY_TURN * delta)
	else:
		rotation.y = lerp_angle(rotation.y, _face, 1.0 - exp(-9.0 * delta))
	_animate(delta)
	if _laser:
		_update_sight()


# --- Guarnição do canhão -----------------------------------------------------

## Larga o canhão destruído, ou o abandona por um tempo para fugir ou lutar de perto.
func _check_post() -> void:
	if not post.alive:
		_leave_post()
		post = null
		_home = global_position
	elif manning and (_flee_t > 0.0 or _cornered()):
		_leave_post()


func _cornered() -> bool:
	if state != State.COMBAT or not _sees or (player.vehicle and not _opponent):
		return false
	return global_position.distance_to(_target_chest()) < POST_FEAR


func _leave_post() -> void:
	if not manning:
		return
	manning = false
	_model.sling(false)
	_model.carry_shell(false)
	_move_cd = 0.0
	_shot_cd = maxf(_shot_cd, 0.7)


## Acompanha a torre. O artilheiro gira as manivelas; o municiador busca e põe a munição.
func _serve(delta: float) -> void:
	_calm_down(delta)
	var before := global_position
	global_position = global_position.move_toward(post.seat(self), post.seat_speed * delta)
	velocity = (global_position - before) / delta
	_face = post.turret.global_rotation.y
	var arms := -0.12 + post.gun.rotation.x * 0.35
	var left := post.reload_left / post.reload_time
	if post.is_gunner(self):
		if not post.on_target():
			arms += sin(Time.get_ticks_msec() * 0.012) * 0.16
	else:
		# Vira para trás, volta com a munição e a empurra para a culatra.
		_face += 0.7 if left < 0.65 else -2.2
		arms = -0.35 if left > 0.25 or left <= 0.0 else 0.0
	_model.carry_shell(not post.is_gunner(self) and left > 0.12 and left < 0.8)
	rotation.y = lerp_angle(rotation.y, _face, 1.0 - exp(-7.0 * delta))
	_model.animate(0.0 if post.carries else Vector2(velocity.x, velocity.z).length(), arms, delta)
	if post.carries and post.is_gunner(self):
		_model.ride_seat()


func _return_to_post(delta: float) -> Vector3:
	_calm_down(delta)
	tactics.cancel()
	_firing = false
	var seat := post.seat(self)
	var to := seat - global_position
	to.y = 0.0
	if to.length() < POST_REACH:
		manning = true
		_model.sling(true)
		return Vector3.ZERO
	if _agent.target_position.distance_to(seat) > 0.5:
		_go(seat)
	var dir := _follow()
	if dir == Vector3.ZERO:
		dir = to.normalized()
	_face = atan2(-dir.x, -dir.z)
	return dir


## Sem ver ninguém, a guarnição passa do combate à vigia e volta à rotina.
func _calm_down(delta: float) -> void:
	_lost_time = 0.0 if _sees else _lost_time + delta
	if state == State.COMBAT and _lost_time > 3.0:
		state = State.SEARCH
		_wait = randf_range(6.0, 10.0)
	elif state == State.SEARCH:
		_wait -= delta
		if _wait <= 0.0:
			state = State.PATROL
			_wait = 0.0


func _look(step: float) -> void:
	_sees = false
	_player_visible = false
	_opponent = null
	if player.alive:
		var to := player.chest() - _eye_pos()
		var dist := to.length()
		var facing := -global_basis.z.dot(to / maxf(dist, 0.01)) > FOV_COS
		if player.vehicle is Tank and dist < TANK_FEAR and _flee_t <= 0.0:
			_flee(player.global_position)
		# Um veículo é visto do dobro da distância.
		var sight := SNIPER_SIGHT if kind == Kind.SNIPER and state != State.PATROL else SIGHT
		sight *= 2.0 if player.vehicle else sight_factor
		if dist < sight and (facing or state == State.COMBAT or dist < 2.5):
			_sees = _clear_line(_eye_pos(), player.chest()) or _clear_line(_eye_pos(), player.eyes())
			_player_visible = _sees
		# Quem abre fogo pode atrair a resposta mesmo quando o jogador está em cobertura.
		if state in [State.SEARCH, State.COMBAT] and not (player.vehicle and kind == Kind.ROCKET):
			var nearest := minf(dist, sight) if _sees else sight
			for member: SquadMember in get_tree().get_nodes_in_group("squad"):
				var distance := _eye_pos().distance_to(member.chest())
				if member.exposed > 0.0 and distance < nearest and _clear_line(_eye_pos(), member.chest()):
					_opponent = member
					nearest = distance
			if _opponent:
				_sees = true
				_enter_combat(_opponent.global_position)
				return
		if _sees:
			_last_seen = player.global_position
			var time: float = lerpf(0.25, 2.2, dist / sight) * (1.8 if player.crouching else 1.0) * Game.level().notice
			if state == State.SEARCH:
				time *= 0.5
			awareness += step / time
			if awareness >= 1.0 and state != State.COMBAT and state != State.CALL:
				_enter_combat(player.global_position)
			return
	if state == State.PATROL:
		awareness = maxf(awareness - step * 0.25, 0.0)


func _enter_combat(pos: Vector3) -> void:
	awareness = 1.0
	_last_seen = pos
	_lost_time = 0.0
	if state == State.COMBAT or state == State.CALL:
		return
	state = State.COMBAT
	_shot_cd = randf_range(1.5, 3.0) if kind == Kind.ROCKET else randf_range(0.45, 0.9)
	_burst = _burst_size()
	_move_cd = randf_range(0.2, 1.5)
	_shout_t = SHOUT_DELAY


## O alarme corre pela voz: mesmo que a frase não saia, os companheiros por perto ficam sabendo.
func _shout() -> void:
	alarm_raised.emit(self)
	var line := Voices.Line.CONTACT
	if player.vehicle is Tank:
		line = Voices.Line.TANK
	elif player.vehicle is Chopper:
		line = Voices.Line.CHOPPER
	Voices.root.say(self, line)
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if e != self and e.global_position.distance_to(global_position) < SHOUT_RANGE:
			e.warned(_last_seen)
	if not player.vehicle and not _opponent:
		tactics.coordinate(self)


func _patrol(delta: float) -> Vector3:
	if _wait > 0.0 or route.is_empty() or stationary:
		_wait -= delta
		if route.is_empty() or stationary:
			if not stationary and global_position.distance_to(_home) > 1.5:
				_go(_home)
				return _follow()
			_face = _home_yaw + sin(Time.get_ticks_msec() * 0.0004 + _home.x) * 0.9
		return Vector3.ZERO
	if _agent.target_position.distance_to(route[_route_i]) > 0.5:
		_go(route[_route_i])
	if _agent.is_navigation_finished():
		_route_i = (_route_i + 1) % route.size()
		_wait = randf_range(1.5, 4.0)
	return _follow()


func _search(delta: float) -> Vector3:
	if tactics.on_maneuver():
		var to := _last_seen - global_position
		_face = atan2(-to.x, -to.z)
		return _follow()
	if hunter:
		_track_cd -= delta
		if _track_cd <= 0.0 and player.alive:
			_track_cd = TRACK_TIME
			_last_seen = player.global_position + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
			_go(_last_seen)
	if stationary or _agent.is_navigation_finished():
		_wait -= delta
		var base := atan2(-(_last_seen.x - global_position.x), -(_last_seen.z - global_position.z))
		_face = base + sin(_wait * 1.7) * (0.35 if stationary else 1.4)
		if _wait <= 0.0 and not hunter:
			state = State.PATROL
			_wait = 0.0
			Voices.root.say(self, Voices.Line.CALM)
		return Vector3.ZERO
	return _follow()


func _combat(delta: float) -> Vector3:
	_lost_time = 0.0 if _sees else _lost_time + delta
	if _lost_time > 3.0 or not player.alive:
		state = State.SEARCH
		_firing = false
		_wait = randf_range(6.0, 10.0)
		if not tactics.on_maneuver():
			_go(_last_seen)
		Voices.root.say(self, Voices.Line.LOST)
		return Vector3.ZERO

	var dir := Vector3.ZERO
	if not stationary:
		_move_cd -= delta
		if _move_cd <= 0.0 and not tactics.on_maneuver():
			_move_cd = randf_range(7.0, 11.0) if kind == Kind.SNIPER else randf_range(2.2, 4.5)
			_go(_pick_position())
		if not _agent.is_navigation_finished():
			dir = _follow()
	var to := _last_seen - global_position
	_face = atan2(-to.x, -to.z)

	_shot_cd -= delta
	if kind == Kind.SNIPER:
		_snipe(delta)
		return Vector3.ZERO if aiming > 0.0 else dir
	if kind == Kind.ROCKET:
		if _sees and _shot_cd <= 0.0 and absf(angle_difference(rotation.y, _face)) < 0.15:
			_shot_cd = randf_range(6.0, 9.0)
			_launch_rocket()
		return dir
	if _sees and _shot_cd <= 0.0 and absf(angle_difference(rotation.y, _face)) < 0.25:
		if not _firing and _shooters() >= Game.level().shooters:
			_shot_cd = randf_range(0.3, 0.7)
			return dir
		_firing = true
		_shoot()
		_burst -= 1
		_shot_cd = 0.35 if kind == Kind.OFFICER else (0.1 if kind == Kind.HEAVY else 0.13)
		if _burst <= 0:
			_firing = false
			_burst = _burst_size()
			_shot_cd = randf_range(2.0, 3.0) if kind == Kind.HEAVY else randf_range(1.0, 2.1)
	elif not _sees:
		_firing = false
	return dir


func _burst_size() -> int:
	match kind:
		Kind.HEAVY:
			return randi_range(16, 24)
		Kind.OFFICER:
			return randi_range(1, 3)
	return randi_range(2, 5)


func _shooters() -> int:
	var n := 0
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		n += 1 if e._firing or e.aiming > 0.0 else 0
	return n


## Escolhe, entre alguns pontos próximos, o que tem linha de tiro e boa distância.
func _pick_position() -> Vector3:
	var best := global_position
	var best_score := -INF
	var ideal := 42.0 if player.vehicle else 18.0
	match kind:
		Kind.SNIPER:
			ideal = 45.0
		Kind.HEAVY:
			ideal = 9.0
		Kind.OFFICER:
			ideal = 26.0
	for i in 7:
		var a := randf() * TAU
		var guess := global_position + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 10.0)
		var p := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, guess)
		var dist := p.distance_to(_last_seen)
		var score := -absf(dist - ideal) + randf() * 5.0
		if _clear_line(p + Vector3(0, 1.5, 0), _last_seen + Vector3(0, 1.3, 0)):
			score += 10.0
		if score > best_score:
			best_score = score
			best = p
	return best


func _target_chest() -> Vector3:
	return _opponent.chest() if _opponent else player.chest()


func _shoot() -> void:
	var from := _muzzle.global_position
	var aim := (_target_chest() - from).normalized()
	var wobble: float = (HEAVY_SPREAD if kind == Kind.HEAVY else SPREAD) * (1.5 if player.sprinting else 1.0) * (1.25 if velocity.length() > 1.0 else 1.0) * Game.level().aim
	aim = (aim + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * wobble).normalized()
	_fire_bullet(from, aim, DAMAGE)
	Sfx.play_at("machine_gun" if kind == Kind.HEAVY else "enemy_shot", from, 2.0)


func _fire_bullet(from: Vector3, aim: Vector3, damage: float) -> void:
	var to := from + aim * 150.0
	var q := PhysicsRayQueryParameters3D.create(from, to, Game.LAYER_SIGHT | Game.LAYER_PLAYER | Game.LAYER_VEHICLE | Game.LAYER_SQUAD | Game.LAYER_CIVILIAN)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		to = hit.position
		if hit.collider == player:
			# O tiro de elite vale mesmo logo depois de outra bala.
			player.take_damage(damage, global_position, kind == Kind.SNIPER)
		elif hit.collider is SquadMember or hit.collider is Hostage:
			hit.collider.take_damage(damage)
		elif hit.collider is Armor:
			hit.collider.take_bullet(damage * 0.5, global_position, hit.position)
			Fx.root.impact(to, hit.normal, Color(1.0, 0.8, 0.4))
			Sfx.play_at("ping", to, -10.0)
		else:
			Fx.root.impact(to, hit.normal, World.dirt, hit.collider)
			Sfx.play_at("impact", to, -6.0)
	Fx.root.soldier_casing(_muzzle, velocity)
	Fx.root.tracer(from, to, Color(1.0, 0.45, 0.25))
	Fx.root.flash(from)


## Persegue o jogador com o laser, trava o ponto e dispara. Sem vê-lo, a mira se desfaz.
func _snipe(delta: float) -> void:
	if aiming <= 0.0:
		if _sees and _shot_cd <= 0.0 and absf(angle_difference(rotation.y, _face)) < 0.15:
			if _shooters() >= Game.level().shooters:
				_shot_cd = randf_range(0.3, 0.7)
				return
			aiming = 0.01
			_aim_at = _target_chest() + Vector3(randf_range(-1.5, 1.5), randf_range(-0.3, 0.6), randf_range(-1.5, 1.5))
		return
	var locked := aiming >= 1.0 - AIM_LOCK / AIM_TIME
	if not _sees and not locked:
		aiming = maxf(aiming - delta * 1.2, 0.0)
		return
	aiming += delta / AIM_TIME
	if not locked:
		_aim_at = _aim_at.move_toward(_target_chest(), AIM_SPEED * delta)
	if aiming >= 1.0:
		aiming = 0.0
		_shot_cd = randf_range(3.0, 4.5)
		var from := _muzzle.global_position
		_fire_bullet(from, from.direction_to(_aim_at), SNIPER_DAMAGE)
		Sfx.play_at("sniper_shot", from, 7.0, 300.0)


func _build_sight() -> void:
	var beam := BoxMesh.new()
	beam.size = Vector3(1, 1, 1)
	_laser = Kit.mesh(self, beam, Vector3.ZERO, Kit.mat(Color(1.0, 0.08, 0.05), 4.0))
	_laser.top_level = true
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 6
	ball.rings = 3
	_glint = Kit.mesh(_arms, ball, SoldierBody.SCOPE, Kit.mat(Color(1.0, 0.85, 0.7), 6.0))
	for mi: MeshInstance3D in [_laser, _glint]:
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false


## Laser até onde ele aponta e o reflexo da luneta, que cresce até o tiro.
func _update_sight() -> void:
	_laser.visible = aiming > 0.0
	_glint.visible = aiming > 0.0
	if aiming <= 0.0:
		return
	var from := _muzzle.global_position
	var to := from + from.direction_to(_aim_at) * 150.0
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		from, to, Game.LAYER_SIGHT | Game.LAYER_PLAYER | Game.LAYER_VEHICLE | Game.LAYER_SQUAD | Game.LAYER_CIVILIAN))
	if hit:
		to = hit.position
	var locked := aiming >= 1.0 - AIM_LOCK / AIM_TIME
	var thick := 0.045 if locked else 0.018
	_laser.look_at_from_position((from + to) / 2.0, to)
	_laser.scale = Vector3(thick, thick, from.distance_to(to))
	# De longe, o reflexo cresce para continuar visível.
	var size := clampf(from.distance_to(player.camera.global_position) * 0.006, 0.06, 0.45)
	_glint.scale = Vector3.ONE * size * lerpf(0.5, 1.3, aiming)


## Passa a pedir reforços quando ele ou alguém por perto está em combate.
func _check_alarm() -> void:
	if state == State.CALL or _calls <= 0 or _call_cd > 0.0 or not player.alive \
			or global_position.distance_to(player.global_position) > CALL_REACH:
		return
	var alarm := state == State.COMBAT
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		if not alarm and e.state == State.COMBAT and e.global_position.distance_to(global_position) < ALARM_RANGE:
			alarm = true
			_last_seen = e._last_seen
	if not alarm:
		return
	state = State.CALL
	_firing = false
	call = 0.0
	_run_left = 4.0
	_announced = false
	_go(_shelter())


## Lugar mais próximo fora da vista do jogador.
func _shelter() -> Vector3:
	var eyes := player.eyes()
	if not _clear_line(_eye_pos(), eyes):
		return global_position
	var best := global_position
	var best_dist := INF
	for i in 16:
		var a := randf() * TAU
		var p := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map,
			global_position + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 14.0))
		var dist := p.distance_to(global_position)
		if dist < best_dist and not _clear_line(p + Vector3(0, 1.62, 0), eyes):
			best = p
			best_dist = dist
	return best


## Corre para o abrigo e transmite parado; levar um tiro obriga a recomeçar.
func _call_backup(delta: float) -> Vector3:
	_run_left -= delta
	if _run_left > 0.0 and not _agent.is_navigation_finished():
		return _follow()
	if not _announced:
		_announced = true
		call_started.emit(self)
		Voices.root.say(self, Voices.Line.RADIO)
	var to := _last_seen - global_position
	_face = atan2(-to.x, -to.z)
	var before := call
	call += delta / CALL_TIME
	if floorf(before * CALL_TIME) != floorf(call * CALL_TIME):
		Sfx.play_at("beep", _eye_pos(), 0.0, 60.0)
	if call >= 1.0:
		call = 0.0
		_calls -= 1
		_call_cd = CALL_GAP
		state = State.SEARCH
		_wait = randf_range(6.0, 10.0)
		_go(global_position)
		call_finished.emit(self)
	return Vector3.ZERO


func _launch_rocket() -> void:
	var from := _muzzle.global_position
	var target := _target_chest()
	var dist := from.distance_to(target)
	if player.vehicle:
		target += player.vehicle.velocity * (dist / ROCKET_SPEED) * 0.4
	target += Vector3(randfn(0, 1), randfn(0, 0.5), randfn(0, 1)) * dist * 0.025 * Game.level().aim
	Shell.launch(from, from.direction_to(target) * ROCKET_SPEED, ROCKET_DAMAGE, self, Shell.Kind.ROCKET)
	Fx.root.flash(from)
	Sfx.play_at("rocket", from, 4.0, 250.0)


func _die() -> void:
	state = State.DEAD
	var fallen := post.fall_spot(self) if manning else global_position
	manning = false
	_model.carry_shell(false)
	_firing = false
	aiming = 0.0
	call = 0.0
	if _laser:
		_update_sight()
	remove_from_group("enemies")
	Voices.root.hush(self)
	_alert_witness()
	collision_layer = 0
	velocity = Vector3.ZERO
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
	var side := 1.0 if randf() < 0.5 else -1.0
	tw.tween_property(_model, "rotation", Vector3(side * PI / 2.0, 0, randf_range(-0.3, 0.3)), 0.5) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_model, "position:y", 0.16, 0.5)
	if fallen != global_position:
		tw.tween_property(self, "global_position", fallen, 0.45)
	tw.tween_property(_arms, "rotation:x", -1.1, 0.4)
	# O corpo caindo chama a atenção só de quem está bem perto.
	get_tree().call_group("enemies", "hear", global_position, 8.0)
	died.emit(self)


## Quem já está alerta e vê o companheiro cair avisa os outros.
func _alert_witness() -> void:
	var witness: Enemy
	var nearest := 20.0
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		var dist := e.global_position.distance_to(global_position)
		if e.state != State.PATROL and dist < nearest and _clear_line(e.mouth(), mouth()):
			witness = e
			nearest = dist
	if witness:
		Voices.root.say_later(0.7, witness, Voices.Line.DOWN)


func _go(pos: Vector3) -> void:
	if not stationary:
		_agent.target_position = pos


func _follow() -> Vector3:
	if _agent.is_navigation_finished():
		return Vector3.ZERO
	var to := _agent.get_next_path_position() - global_position
	to.y = 0.0
	if to.length() < 0.05:
		return Vector3.ZERO
	to = to.normalized()
	if (state != State.COMBAT and not tactics.on_maneuver()) or _flee_t > 0.0 or tactics.retreating():
		_face = atan2(-to.x, -to.z)
	return to


func _eye_pos() -> Vector3:
	return global_position + Vector3(0, 1.62, 0)


func _clear_line(from: Vector3, to: Vector3) -> bool:
	if Fx.root.smoke_blocks(from, to):
		return false
	var q := PhysicsRayQueryParameters3D.create(from, to, Game.LAYER_SIGHT)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _animate(delta: float) -> void:
	var arm_goal := -0.55
	if state == State.COMBAT:
		var to := _last_seen + Vector3(0, 1.2, 0) - (global_position + Vector3(0, 1.4, 0))
		arm_goal = atan2(to.y, Vector2(to.x, to.z).length())
	elif state == State.SEARCH:
		arm_goal = -0.15
	_model.animate(Vector2(velocity.x, velocity.z).length(), arm_goal, delta)
	if kind == Kind.OFFICER:
		_model.use_radio(call > 0.0, delta)


func _build_model() -> void:
	var cloth := Color(0.36, 0.33, 0.29).lightened(randf() * 0.12)
	var pants := Color(0.27, 0.26, 0.24)
	var vest := Color(0.2, 0.21, 0.19)
	match kind:
		Kind.SNIPER:
			cloth = Color(0.55, 0.47, 0.32)
			pants = Color(0.46, 0.39, 0.27)
			vest = Color(0.42, 0.37, 0.24)
		Kind.HEAVY:
			cloth = Color(0.2, 0.2, 0.21)
			pants = Color(0.18, 0.18, 0.19)
			vest = Color(0.27, 0.29, 0.31)
		Kind.OFFICER:
			cloth = Color(0.3, 0.34, 0.22)
			pants = Color(0.2, 0.22, 0.16)
			vest = Color(0.33, 0.24, 0.15)
	var red := Color("cd3926")
	_model = SoldierBody.new(cloth, pants, vest, red, kind)
	add_child(_model)
	_arms = _model.arms
	_muzzle = _model.muzzle
