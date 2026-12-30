class_name Infected
extends Enemy
## Compatível com tiros, granadas, veículos, marcação e contagem de baixas.
## Os infectados procuram a origem do som. Só a horda convocada rastreia a equipe.
enum Stage { WALKER, RUNNER, SCREAMER, BRUTE, CRAWLER, SOLDIER, ZERO }
const LABELS := ["Infectado", "Corredor", "Gritador", "Brutamontes", "Rastejante", "Militar", "Paciente Zero"]
const LIFE := [75, 85, 115, 370, 55, 165, 1850]
const SPEED := [2.4, 6.7, 3.5, 4.35, 2.8, 3.35, 5.6]
const SIZE := [1.0, 1.0, 1.14, 1.53, 1.0, 1.0, 2.1]
const BITE := [10, 9, 11, 24, 8, 15, 35]
const TURN_TIME := 2.8

signal bitten(victim: Node)
signal screamed(source: Infected)

var stage: Stage
var body: InfectedBody
var lure_left := 0.0
var turning := 0.0
var windup := 0.0
var swing := 0.0
var _cooldown := 0.0
var _rage := 0.0
var _lure_at := Vector3.ZERO
var _destination := Vector3.ZERO
var _scream_cd := 0.0
var _target: Node3D
var _striking_at := Vector3.ZERO
var _shrieking := false
var _stride_left := 0.0
var _motor_hit := 0.0
var _sway := 0.0


func _init(form := Stage.WALKER) -> void:
	stage = form


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = Game.LAYER_ENEMY
	collision_mask = Game.LAYER_WORLD | Game.LAYER_LIMIT
	floor_snap_length = 0.5
	var cap := CapsuleShape3D.new()
	cap.radius = 0.49 if stage in [Stage.BRUTE, Stage.ZERO] else 0.34
	cap.height = 0.88 if stage == Stage.CRAWLER else 1.81 * SIZE[stage]
	Kit.collider(self, cap, Vector3.UP * cap.height * 0.5)
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.65
	_agent.target_desired_distance = 0.6
	add_child(_agent)
	body = InfectedBody.new(stage)
	body.scale = Vector3.ONE * SIZE[stage]
	add_child(body)
	health = LIFE[stage]
	_home = global_position
	_last_seen = _home
	_destination = _home
	_think = randf_range(0.0, 0.22)
	_sway = randf_range(-1, 1)
	body.time = _sway * PI
	_target = player
	var toward := player.global_position - global_position
	rotation.y = atan2(-toward.x, -toward.z)
	_wait = randf_range(2, 6)


func title() -> String:
	return LABELS[stage]


func mouth() -> Vector3:
	return global_position + Vector3.UP * (0.62 if stage == Stage.CRAWLER else 1.42 * SIZE[stage])


func raised_alarm() -> bool:
	return state == State.COMBAT


func is_head(point: Vector3) -> bool:
	# Ao se dobrar, a cabeça desce quase meio metro.
	if turning > 0:
		return absf(point.y - body.head.global_position.y - 0.06) < 0.22
	return point.y - global_position.y > (0.62 if stage == Stage.CRAWLER else 1.39 * SIZE[stage])


func is_plated(_from: Vector3, head := false) -> bool:
	return not head and stage in [Stage.BRUTE, Stage.SOLDIER]


func take_damage(amount: float, from: Vector3, head := false, point := Vector3.INF) -> void:
	if not is_alive():
		return
	if head and stage in [Stage.WALKER, Stage.RUNNER, Stage.SCREAMER, Stage.CRAWLER]:
		health = 0
	var plated := is_plated(from, head)
	health -= amount * (0.58 if plated else 1.0)
	if amount > 0 or health <= 0:
		body.hit.strike(amount, from, point, head, plated, stage == Stage.CRAWLER)
	if health <= 0:
		_die()
		return
	hear(from, INF)
	if _shrieking and amount >= 25:
		windup = 0
		_shrieking = false
		_scream_cd = 3.0


func _die() -> void:
	state = State.DEAD
	collision_layer = 0
	remove_from_group("enemies")
	set_physics_process(false)
	var tw := body.hit.fall()
	for hand in body.hands:
		tw.parallel().tween_property(hand, "rotation:x", 1.42 if stage == Stage.CRAWLER else 0.0, 0.32)
	tw.tween_property(body, "position:y", -1.6, 1.5).set_delay(6)
	tw.tween_callback(queue_free)
	died.emit(self)


func hear(pos: Vector3, radius: float) -> void:
	if not is_alive() or lure_left > 0 or global_position.distance_to(pos) > radius:
		return
	if not _sees or radius == INF:
		_last_seen = pos
		_rage = maxf(_rage, clampf(radius / 4, 4, 16))
		state = State.COMBAT if radius == INF else State.SEARCH
		_think = 0


func flee_grenade(pos: Vector3) -> void:
	hear(pos, 9)


func divert(to: Vector3, seconds: float) -> void:
	if stage in [Stage.ZERO, Stage.BRUTE]:
		return
	lure_left = seconds
	_lure_at = to
	windup = 0
	_shrieking = false
	_think = 0


func mutate() -> void:
	if stage == Stage.WALKER and is_alive() and turning <= 0:
		turning = TURN_TIME
		windup = 0
		swing = 0
		body.growth.show()
		Sfx.play_at("zm_turn", global_position, -3, 35)


func _target_point() -> Vector3:
	if _target is SquadMember:
		return _target.chest()
	return player.chest()


func _pick_target() -> void:
	_target = player
	var nearest := global_position.distance_to(player.global_position)
	if stage == Stage.ZERO:
		return
	for member: SquadMember in get_tree().get_nodes_in_group("squad"):
		var d := global_position.distance_to(member.global_position)
		if d < nearest and d < 20 and _clear_line(mouth(), member.chest()):
			_target = member
			nearest = d


func _decide() -> void:
	_pick_target()
	var p := _target_point()
	var dist := global_position.distance_to(_target.global_position)
	var vision := (10 if player.crouching and _target == player else 23) / sqrt(Game.level().notice)
	_sees = dist < maxf(vision, 42 if state == State.COMBAT else 0) and _clear_line(mouth(), p)
	if lure_left > 0:
		state = State.SEARCH
		_seek(_lure_at)
		return
	if _sees:
		_rage = 5
		_last_seen = _target.global_position
		state = State.COMBAT
		if stage == Stage.SCREAMER and _scream_cd <= 0 and _cooldown <= 0:
			_shrieking = true
			windup = 1.65
			Sfx.play_at("zm_turn", mouth(), 0, 40)
			return
		if dist <= _reach() and _cooldown <= 0:
			_striking_at = _target.global_position
			windup = 1.0 if stage == Stage.ZERO else 0.6 if stage == Stage.BRUTE else 0.32
			return
	elif hunter:
		_last_seen = player.global_position
		state = State.COMBAT
	elif _rage <= 0:
		state = State.PATROL
		if _wait <= 0 and not stationary:
			_wait = randf_range(4, 8)
			_last_seen = _home + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
	else:
		state = State.SEARCH
	_seek(_last_seen)


func _seek(to: Vector3) -> void:
	if to.distance_squared_to(_destination) > 0.16 or _agent.is_navigation_finished():
		_destination = to
		_agent.target_position = to


func _reach() -> float:
	var reach := 3.65 if stage == Stage.ZERO else 2.25 if stage == Stage.BRUTE else 1.55
	return reach + (1.6 if player.vehicle and _target == player else 0.0)


func _strike() -> void:
	if _shrieking:
		_shrieking = false
		_scream_cd = 12
		Sfx.play_at("zm_scream", mouth(), 3, 90)
		get_tree().call_group("enemies", "hear", global_position, 67.0)
		screamed.emit(self)
		return
	swing = 0.36
	_cooldown = 2.6 if stage == Stage.ZERO else 1.35
	if stage in [Stage.ZERO, Stage.BRUTE]:
		Sfx.play_at("zm_stomp", global_position, 2, 50)
		if global_position.distance_to(player.global_position) < 8:
			player.add_shake(0.45)
	if _target is SquadMember and (_target.health <= 0 or not _target.is_in_group("squad")):
		return
	if global_position.distance_to(_target.global_position) > _reach() + 0.38 or not _clear_line(mouth(), _target_point()):
		return
	if stage == Stage.ZERO and _striking_at.distance_to(_target.global_position) > 2.1:
		return
	if _target is SquadMember:
		_target.take_damage(BITE[stage])
	elif player.vehicle:
		player.vehicle.take_damage(BITE[stage] * 3.0, global_position)
		return
	else:
		var before := player.health
		player.take_damage(BITE[stage], global_position)
		if player.health == before:
			return
	if _target.health > 0:
		bitten.emit(_target)


func _physics_process(delta: float) -> void:
	if not is_alive() or not player.alive:
		return
	_think -= delta
	_wait -= delta
	_rage -= delta
	lure_left -= delta
	_scream_cd -= delta
	_cooldown -= delta
	_motor_hit -= delta
	swing = maxf(0, swing - delta)
	if player.vehicle and _motor_hit <= 0 and player.vehicle.velocity.length() > 6 and global_position.distance_to(player.vehicle.global_position) < 2.7:
		_motor_hit = 1.0
		take_damage(180, player.global_position)
		if not is_alive():
			return
	var dir := Vector3.ZERO
	if turning > 0:
		turning = maxf(0, turning - delta)
		if turning == 0:
			# A transformação não apaga o dano recebido durante o aviso.
			health += LIFE[Stage.RUNNER] - LIFE[stage]
			stage = Stage.RUNNER
			_think = 0
			hear(player.global_position, INF)
	elif windup > 0:
		windup -= delta
		if windup <= 0:
			_strike()
			_think = 0
	elif swing <= 0:
		if _think <= 0:
			_think = randf_range(0.18, 0.29)
			_decide()
		if windup <= 0 and not _agent.is_navigation_finished():
			dir = _agent.get_next_path_position() - global_position
			dir.y = 0
			dir = dir.normalized()
			if state == State.COMBAT and _sees and _target.global_position.distance_to(global_position) < _reach() * 0.84:
				dir = Vector3.ZERO
			elif state == State.COMBAT and _destination.distance_to(global_position) > 2.0:
				dir = dir.rotated(Vector3.UP, 0.13 * _sway)
	var facing := dir
	if windup > 0:
		facing = _target.global_position - global_position if _shrieking else _striking_at - global_position
	if facing.length_squared() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-facing.x, -facing.z), minf(1, delta * 10))
	var speed := _pace()
	velocity = dir * speed + Vector3.UP * (velocity.y - 17 * delta)
	move_and_slide()
	body.pose(delta, stage, dir.length() * speed, maxf(windup, 0), clampf(turning, 0, 1), swing * 2.7)
	if stage in [Stage.ZERO, Stage.BRUTE] and dir != Vector3.ZERO:
		_stride_left -= delta
		if _stride_left <= 0:
			_stride_left = 0.57
			Sfx.play_at("zm_stomp", global_position, -4, 55)


func _pace() -> float:
	return 0.67 if state == State.PATROL else SPEED[stage] * clampf(1.0 / sqrt(Game.level().notice), 0.82, 1.12)
