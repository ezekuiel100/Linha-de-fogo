class_name Enemy
extends CharacterBody3D
## Inimigo de infantaria: patrulha, investiga barulhos, combate, se reposiciona e foge de granadas.

signal died(enemy: Enemy)

enum State { PATROL, SEARCH, COMBAT, DEAD }

const SIGHT := 58.0
const FOV_COS := 0.42 # cerca de 130 graus no total
const PATROL_SPEED := 1.6
const RUN_SPEED := 4.0
const FLEE_SPEED := 5.2
const DAMAGE := 6.0
## Quantos podem atirar ao mesmo tempo; os outros se posicionam.
const MAX_SHOOTERS := 2
const SPREAD := 0.042
const HEAD_Y := 1.46
## De quanto em quanto tempo o reforço atualiza onde acha que o jogador está.
const TRACK_TIME := 5.0
const ROCKET_SPEED := 45.0
const ROCKET_DAMAGE := 80.0
## Distância em que sai da frente do tanque.
const TANK_FEAR := 12.0

var player: Player
var health := 100.0
var state := State.PATROL
var stationary := false
## Reforço: já chega procurando o jogador e não desiste.
var hunter := false
## Leva um lança-foguete, a ameaça da infantaria contra o tanque.
var rocket := false
var route: Array = []
## 0 = não notou o jogador, 1 = confirmou a ameaça.
var awareness := 0.0

var _agent: NavigationAgent3D
var _home := Vector3.ZERO
var _home_yaw := 0.0
var _route_i := 0
var _wait := 0.0
var _last_seen := Vector3.ZERO
var _lost_time := 0.0
var _sees := false
var _flee_t := 0.0
var _track_cd := 0.0
var _think := 0.0
var _burst := 0
var _firing := false
var _shot_cd := 0.0
var _move_cd := 0.0
var _face := 0.0
var _model: SoldierBody
var _arms: Node3D
var _muzzle: Marker3D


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
	_agent.path_desired_distance = 0.6
	_agent.target_desired_distance = 0.8
	add_child(_agent)
	_build_model()
	_home = global_position
	_home_yaw = rotation.y
	_face = rotation.y
	_think = randf() * 0.15
	if hunter:
		state = State.SEARCH


func is_alive() -> bool:
	return state != State.DEAD


func sees_player() -> bool:
	return _sees


func is_head(point: Vector3) -> bool:
	return point.y - global_position.y > HEAD_Y


func take_damage(amount: float, from: Vector3) -> void:
	if state == State.DEAD:
		return
	health -= amount
	if health <= 0.0:
		_die()
		return
	_enter_combat(from)
	_shot_cd = maxf(_shot_cd, 0.35)


## Chamado em grupo quando alguém faz barulho.
func hear(pos: Vector3, radius: float) -> void:
	if state == State.DEAD or state == State.COMBAT:
		return
	if global_position.distance_to(pos) > radius:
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
	if state == State.DEAD or global_position.distance_to(pos) > Grenade.RADIUS or randf() < 0.35:
		return
	_flee(pos)


func _flee(pos: Vector3) -> void:
	if stationary:
		return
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

	var dir := Vector3.ZERO
	var speed := PATROL_SPEED if state == State.PATROL else RUN_SPEED
	if _flee_t > 0.0:
		_flee_t -= delta
		dir = _follow()
		speed = FLEE_SPEED
	else:
		match state:
			State.PATROL:
				dir = _patrol(delta)
			State.SEARCH:
				dir = _search(delta)
			State.COMBAT:
				dir = _combat(delta)

	velocity.x = move_toward(velocity.x, dir.x * speed, 18.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, 18.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 13.0 * delta
	move_and_slide()
	rotation.y = lerp_angle(rotation.y, _face, 1.0 - exp(-9.0 * delta))
	_animate(delta)


func _look(step: float) -> void:
	_sees = false
	if player.alive:
		var to := player.chest() - _eye_pos()
		var dist := to.length()
		var facing := -global_basis.z.dot(to / maxf(dist, 0.01)) > FOV_COS
		if player.vehicle is Tank and dist < TANK_FEAR and _flee_t <= 0.0:
			_flee(player.global_position)
		# Um veículo é visto do dobro da distância.
		var sight := SIGHT * (2.0 if player.vehicle else 1.0)
		if dist < sight and (facing or state == State.COMBAT or dist < 2.5):
			_sees = _clear_line(_eye_pos(), player.chest()) or _clear_line(_eye_pos(), player.eyes())
		if _sees:
			_last_seen = player.global_position
			var time := lerpf(0.25, 2.2, dist / sight) * (1.8 if player.crouching else 1.0)
			if state == State.SEARCH:
				time *= 0.5
			awareness += step / time
			if awareness >= 1.0 and state != State.COMBAT:
				_enter_combat(player.global_position)
				get_tree().call_group("enemies", "hear", player.global_position, 30.0)
			return
	if state == State.PATROL:
		awareness = maxf(awareness - step * 0.25, 0.0)


func _enter_combat(pos: Vector3) -> void:
	awareness = 1.0
	_last_seen = pos
	_lost_time = 0.0
	if state == State.COMBAT:
		return
	state = State.COMBAT
	_shot_cd = randf_range(1.5, 3.0) if rocket else randf_range(0.45, 0.9)
	_burst = randi_range(2, 4)
	_move_cd = randf_range(0.2, 1.5)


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
		return Vector3.ZERO
	return _follow()


func _combat(delta: float) -> Vector3:
	_lost_time = 0.0 if _sees else _lost_time + delta
	if _lost_time > 3.0 or not player.alive:
		state = State.SEARCH
		_firing = false
		_wait = randf_range(6.0, 10.0)
		_go(_last_seen)
		return Vector3.ZERO

	var dir := Vector3.ZERO
	if not stationary:
		_move_cd -= delta
		if _move_cd <= 0.0:
			_move_cd = randf_range(2.2, 4.5)
			_go(_pick_position())
		if not _agent.is_navigation_finished():
			dir = _follow()
	var to := _last_seen - global_position
	_face = atan2(-to.x, -to.z)

	_shot_cd -= delta
	if rocket:
		if _sees and _shot_cd <= 0.0 and absf(angle_difference(rotation.y, _face)) < 0.15:
			_shot_cd = randf_range(6.0, 9.0)
			_launch_rocket()
		return dir
	if _sees and _shot_cd <= 0.0 and absf(angle_difference(rotation.y, _face)) < 0.25:
		if not _firing and _shooters() >= MAX_SHOOTERS:
			_shot_cd = randf_range(0.3, 0.7)
			return dir
		_firing = true
		_shoot()
		_burst -= 1
		_shot_cd = 0.13
		if _burst <= 0:
			_firing = false
			_burst = randi_range(2, 5)
			_shot_cd = randf_range(1.0, 2.1)
	elif not _sees:
		_firing = false
	return dir


func _shooters() -> int:
	var n := 0
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		n += 1 if e._firing else 0
	return n


## Escolhe, entre alguns pontos próximos, o que tem linha de tiro e boa distância.
func _pick_position() -> Vector3:
	var best := global_position
	var best_score := -INF
	for i in 7:
		var a := randf() * TAU
		var guess := global_position + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 10.0)
		var p := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, guess)
		var dist := p.distance_to(_last_seen)
		var score := -absf(dist - (42.0 if player.vehicle else 18.0)) + randf() * 5.0
		if _clear_line(p + Vector3(0, 1.5, 0), _last_seen + Vector3(0, 1.3, 0)):
			score += 10.0
		if score > best_score:
			best_score = score
			best = p
	return best


func _shoot() -> void:
	var from := _muzzle.global_position
	var aim := (player.chest() - from).normalized()
	var wobble := SPREAD * (1.5 if player.sprinting else 1.0) * (1.25 if velocity.length() > 1.0 else 1.0)
	aim = (aim + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * wobble).normalized()
	var to := from + aim * 150.0
	var q := PhysicsRayQueryParameters3D.create(from, to, Game.LAYER_SIGHT | Game.LAYER_PLAYER | Game.LAYER_VEHICLE)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		to = hit.position
		if hit.collider == player:
			player.take_damage(DAMAGE, global_position)
		elif hit.collider is Armor:
			hit.collider.take_bullet(DAMAGE * 0.5, global_position)
			Fx.root.impact(to, hit.normal, Color(1.0, 0.8, 0.4), false)
			Sfx.play_at("ping", to, -10.0)
		else:
			Fx.root.impact(to, hit.normal, World.dirt)
			Sfx.play_at("impact", to, -6.0)
	Fx.root.tracer(from, to, Color(1.0, 0.45, 0.25))
	Fx.root.flash(from)
	Sfx.play_at("enemy_shot", from, 2.0)


func _launch_rocket() -> void:
	var from := _muzzle.global_position
	var target := player.chest()
	var dist := from.distance_to(target)
	if player.vehicle:
		target += player.vehicle.velocity * (dist / ROCKET_SPEED) * 0.4
	target += Vector3(randfn(0, 1), randfn(0, 0.5), randfn(0, 1)) * dist * 0.025
	Shell.launch(from, from.direction_to(target) * ROCKET_SPEED, ROCKET_DAMAGE, self, Shell.Kind.ROCKET)
	Fx.root.flash(from)
	Sfx.play_at("rocket", from, 4.0, 250.0)


func _die() -> void:
	state = State.DEAD
	_firing = false
	remove_from_group("enemies")
	collision_layer = 0
	velocity = Vector3.ZERO
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
	var side := 1.0 if randf() < 0.5 else -1.0
	tw.tween_property(_model, "rotation", Vector3(side * PI / 2.0, 0, randf_range(-0.3, 0.3)), 0.5) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_model, "position:y", 0.16, 0.5)
	tw.tween_property(_arms, "rotation:x", -1.1, 0.4)
	# O corpo caindo chama a atenção só de quem está bem perto.
	get_tree().call_group("enemies", "hear", global_position, 8.0)
	died.emit(self)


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
	if state != State.COMBAT or _flee_t > 0.0:
		_face = atan2(-to.x, -to.z)
	return to


func _eye_pos() -> Vector3:
	return global_position + Vector3(0, 1.62, 0)


func _clear_line(from: Vector3, to: Vector3) -> bool:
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


func _build_model() -> void:
	_model = SoldierBody.new(Color(0.36, 0.33, 0.29).lightened(randf() * 0.12), Color(0.27, 0.26, 0.24),
		Color(0.2, 0.21, 0.19), Color(0.65, 0.1, 0.08), rocket)
	add_child(_model)
	_arms = _model.arms
	_muzzle = _model.muzzle
