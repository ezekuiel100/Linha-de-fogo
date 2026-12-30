class_name PatrolVehicle
extends Vehicle

enum Kind { JEEP, TRUCK, APC, BIKE, DRONE, BOAT }
const LABELS := ["Jipe", "Caminhão", "Blindado", "Moto", "Drone", "Lancha"]
const SPEEDS := [23.0, 16.0, 14.0, 32.0, 25.0, 21.0]
const HP := [310, 410, 820, 140, 95, 420]
## Por tipo: arrancada, distância entre eixos, aderência na curva e meia largura e comprimento do apoio.
const PULL := [12.0, 10.5, 10.5, 17.0, 30.0, 9.0]
const AXLES := [2.6, 3.9, 3.6, 1.6, 1.0, 3.4]
const CORNER := [15.0, 9.5, 11.0, 17.0, 0.0, 8.0]
const REACH := [Vector2(0.95, 1.3), Vector2(1.2, 2.0), Vector2(1.2, 2.0), Vector2(0.3, 0.84), Vector2.ONE, Vector2.ONE]
## Giro máximo das rodas da frente, parado e em velocidade máxima.
const LOCK_SLOW := 0.6
const LOCK_FAST := 0.16
## Quanto a derrapagem perde por segundo, normal e com o freio de mão.
const GRIP := 26.0
const SLIDE_GRIP := 6.0
const WATER_GRIP := 7.0
## Batida mais lenta do que isso não machuca.
const SAFE_IMPACT := 7.0
## Abaixo disso, ninguém é atropelado.
const RUN_OVER := 5.0
const PAINT := Color("546040")
const DARK := Color("202628")
const GLASS := Color("294554")

var kind := Kind.JEEP
var armed := false
var contacts: Array[Node3D] = []
var _passengers: Array[SquadMember] = []
var _speed := 0.0
## Velocidade de lado, quando o veículo derrapa.
var _slip := 0.0
var _wheel_turn := 0.0
var _yaw_rate := 0.0
## Freio de mão puxado.
var _braking := false
## Fora do chão depois de uma lombada.
var _airborne := false
var _lift := 0.0
var _level := 0.0
var _crash_cd := 0.0
## Rodas do modelo: {node, front, radius}.
var _wheels: Array[Dictionary] = []
var _dust: CPUParticles3D
var _scan := 0.0
var _home: Transform3D
var _operator: Transform3D
var _rotors: Array[Node3D] = []
var _sound := AudioStreamPlayer3D.new()


func _ready() -> void:
	team = Team.PLAYER
	max_health = HP[kind]
	armed = kind in [Kind.JEEP, Kind.APC, Kind.BOAT]
	has_sight = armed or kind == Kind.DRONE
	bulletproof = kind == Kind.APC
	soft = not bulletproof
	directional = bulletproof
	hull_name = LABELS[kind].to_upper()
	entry_action = "operar " + LABELS[kind]
	chase = 5.0 if kind in [Kind.DRONE, Kind.BIKE] else 8.5
	turn_rate = 3.5
	pitch_rate = 2.4
	pitch_min = -0.75
	pitch_max = 0.95
	has_smoke = kind == Kind.APC
	super()
	_set_ram(Vector3(REACH[kind].x * 2.0 + 0.5, 1.6, AXLES[kind] + 2.0))
	if kind != Kind.DRONE:
		_dust = Fx.puffs(Color(0.88, 0.94, 0.96) if kind == Kind.BOAT else World.dirt.lightened(0.18), 18, 1.0)
		_dust.position = Vector3(0, 0.25, AXLES[kind] * 0.5 + 0.7)
		_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_dust.emission_box_extents = Vector3(REACH[kind].x, 0.05, 0.2)
		_dust.scale_amount_min = 0.3
		_dust.scale_amount_max = 0.9
		_dust.initial_velocity_max = 1.1
		_dust.spread = 60.0
		add_child(_dust)
	_home = global_transform
	if kind == Kind.DRONE:
		exits.push_front(Vector3.ZERO)
	_sound.stream = Sfx.stream("engine")
	_sound.bus = Settings.EFFECTS
	_sound.unit_size = 6
	add_child(_sound)


func boarded(player: Player) -> void:
	_operator = player.global_transform
	_level = global_position.y
	_lift = 0.0
	_sound.play()
	if kind not in [Kind.TRUCK, Kind.APC]:
		return
	for member: SquadMember in get_tree().get_nodes_in_group("squad"):
		if member.squad.holding or member.global_position.distance_to(global_position) > 22:
			continue
		_passengers.append(member)
		member.remove_from_group("squad")
		member.collision_layer = 0
		member.set_physics_process(false)
		member.hide()
		member.global_position = center()


func has_passenger(member: SquadMember) -> bool:
	return member in _passengers


func disembarked() -> void:
	_sound.stop()
	_speed = 0
	_slip = 0.0
	_airborne = false
	_braking = false
	velocity = Vector3.ZERO
	if _dust:
		_dust.emitting = false
	if kind == Kind.DRONE and alive:
		global_transform = _home
		reset_physics_interpolation()
	for i in _passengers.size():
		var member := _passengers[i]
		var at := to_global(Vector3((i - 1) * 1.8, 0, 4))
		member.global_position = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, at)
		member.reset_physics_interpolation()
		member.add_to_group("squad")
		member.collision_layer = Game.LAYER_SQUAD
		member.show()
		member.set_physics_process(true)
	_passengers.clear()


func _destroy() -> void:
	if kind == Kind.DRONE and driver:
		var crash := global_transform
		driver.leave()
		global_transform = crash
	else:
		disembarked()
	super()
	if kind == Kind.DRONE and not driver:
		queue_free()


func exit_transform() -> Transform3D:
	return _operator if kind == Kind.DRONE else global_transform


func eye() -> Vector3:
	return super() + Vector3.UP * 0.38


func center() -> Vector3:
	return global_position + Vector3.UP * (0.55 if kind == Kind.DRONE else 1.05)


func control(player: Player) -> void:
	machine_gun = armed and (Input.is_action_pressed("fire") or Input.is_action_pressed("machine_gun"))
	_braking = kind not in [Kind.DRONE, Kind.BOAT] and Input.is_action_pressed("crouch")
	if has_smoke and Input.is_action_just_pressed("grenade"):
		deploy_smoke(player.yaw)


func view_fov() -> float:
	return 0.0 if kind == Kind.DRONE else 7.0 * clampf((absf(_speed) - 8.0) / 24.0, 0.0, 1.0)


func view_roll() -> float:
	return model.rotation.z * (0.4 if kind == Kind.BIKE else 0.25)


func status() -> String:
	var info := "%d km/h" % (velocity.length() * 3.6)
	if kind == Kind.DRONE:
		return info + Settings.hint("   {jump} / {crouch}") + "   •   %d contatos" % contacts.size()
	if kind in [Kind.APC, Kind.TRUCK]:
		info += "   %d a bordo" % _passengers.size()
	if has_smoke:
		info += "   Fumaça [%s] " % Settings.key("grenade") + ("pronta" if smoke_left <= 0.0 else "%d s" % ceili(smoke_left))
	if armed:
		info += "   Travada" if overheated else "   MG %d%%" % (heat * 100)
	return info


func _physics_process(delta: float) -> void:
	super(delta)
	if not driver:
		return
	_crash_cd = maxf(_crash_cd - delta, 0.0)
	var throttle := Input.get_axis("move_back", "move_forward")
	var turn := Input.get_axis("move_right", "move_left")
	if kind == Kind.DRONE:
		_hover(delta, throttle, turn)
	else:
		_drive(delta, throttle, turn)
		for member in _passengers:
			member.global_position = center()
		_make_noise(delta, 38)
	_tune_engine(throttle)


func _hover(delta: float, throttle: float, turn: float) -> void:
	rotation.y = driver.yaw
	var climb := Input.get_axis("crouch", "jump")
	var wish: Vector3 = global_basis * Vector3(-turn, climb * 0.65, -throttle).limit_length() * SPEEDS[kind] * power_factor()
	velocity = velocity.move_toward(wish, PULL[kind] * (1.6 if wish.is_zero_approx() else 1.0) * delta)
	move_and_slide()
	global_position.y = clampf(global_position.y, world.height(global_position.x, global_position.z) + 0.25, 95)
	var local: Vector3 = global_basis.inverse() * velocity / SPEEDS[kind]
	model.rotation = model.rotation.lerp(Vector3(local.z * 0.32, 0, -local.x * 0.32), 1.0 - exp(-7.0 * delta))
	for rotor in _rotors:
		rotor.rotate_y(delta * 42)
	_scan -= delta
	if _scan <= 0:
		_scan = 0.3
		_survey()


## Direção de rodas: só vira andando, inverte na ré e perde a traseira com o freio de mão.
func _drive(delta: float, throttle: float, turn: float) -> void:
	var boat := kind == Kind.BOAT
	var top: float = SPEEDS[kind] * power_factor()
	if not boat:
		top *= clampf(1.0 - 0.9 * sin(_slope.x) * signf(throttle), 0.5, 1.1)
	var pace := clampf(absf(_speed) / SPEEDS[kind], 0.0, 1.0)

	_wheel_turn = move_toward(_wheel_turn, turn * lerpf(LOCK_SLOW, LOCK_FAST, sqrt(pace)), 2.6 * delta)
	if boat:
		# O motor de popa empurra a traseira: com ele ligado, vira até quase parada.
		var push := clampf(_speed / 6.0, -1.0, 1.0)
		if absf(push) < 0.35 and throttle != 0.0:
			push = 0.35 * signf(throttle)
		_yaw_rate = move_toward(_yaw_rate, turn * push * 1.15, 2.6 * delta)
	elif _airborne:
		_yaw_rate = move_toward(_yaw_rate, 0.0, 4.0 * delta)
	else:
		var most: float = CORNER[kind] * (1.9 if _braking else 1.0) / maxf(absf(_speed), 1.0)
		var sharp := 1.7 if _braking else 1.0
		_yaw_rate = clampf(_speed * tan(_wheel_turn * sharp) / AXLES[kind], -minf(most, 2.2), minf(most, 2.2))

	# O casco vira, mas o embalo continua na direção antiga até os pneus segurarem.
	var flat := global_basis.x * _slip - global_basis.z * _speed
	rotate_y(_yaw_rate * delta)
	_speed = -flat.dot(global_basis.z)
	_slip = flat.dot(global_basis.x)
	var was := _speed
	if not _airborne:
		_slip = move_toward(_slip, 0.0, (WATER_GRIP if boat else (SLIDE_GRIP if _braking else GRIP)) * delta)
		_speed = move_toward(_speed, 0.0 if _braking else throttle * (top if throttle > 0 else top * 0.4), _push(throttle, pace) * delta)
	var pull := (_speed - was) / delta

	velocity = global_basis.x * _slip - global_basis.z * _speed
	var before := global_position
	var wish := velocity
	move_and_slide()
	var moved := (global_position - before) / delta
	moved.y = 0.0
	_speed = -moved.dot(global_basis.z)
	_slip = moved.dot(global_basis.x)
	_crash(wish.length() - moved.length(), before + wish.normalized() * 2.0)
	if boat:
		_float(before, pull)
	else:
		_run_over()
		_follow_ground(delta)
		if kind == Kind.BIKE:
			_slope.z = lerpf(_slope.z, clampf(_yaw_rate * _speed * 0.034, -0.6, 0.6), 1.0 - exp(-7.0 * delta))
			_spring(delta, Vector2(pull * 0.004, 0.0))
		else:
			_spring(delta, Vector2(clampf(pull, -24.0, 24.0) * 0.0035, -_yaw_rate * _speed * 0.0045))
	velocity = (global_position - before) / delta

	# O olhar acompanha a curva; mirando ou atirando, fica preso ao alvo.
	if not machine_gun and not (has_sight and Input.is_action_pressed("aim")):
		driver.yaw = wrapf(driver.yaw + _yaw_rate * delta, -PI, PI)
	for wheel in _wheels:
		wheel.node.rotation.x = wrapf(wheel.node.rotation.x - (0.0 if _braking and not wheel.front else _speed / wheel.radius) * delta, -PI, PI)
		if wheel.front:
			wheel.node.rotation.y = _wheel_turn
	_dust.emitting = not _airborne and (absf(_speed) > 5.0 or absf(_slip) > 2.0)


## Força disponível agora: arranca bem, perde fôlego perto da máxima, freia forte e solta devagar.
func _push(throttle: float, pace: float) -> float:
	if _braking:
		return 10.0
	if throttle == 0.0:
		return 5.0
	if throttle * _speed < 0.0:
		return 22.0
	return PULL[kind] * (1.0 - 0.6 * pace * pace)


## Segue o relevo; passando depressa por uma lombada, salta e cai com o peso na suspensão.
func _follow_ground(delta: float) -> void:
	var rest := _read_ground(REACH[kind])
	var rise: float = (rest.level - _level) / delta
	# Um degrau (cais, rampa) não é lombada: só acompanha.
	var step := absf(rise) > absf(_speed) * 1.2 + 3.0
	_level = rest.level
	if step:
		_lift = 0.0
		_airborne = false
		global_position.y = rest.level
	else:
		_lift -= GRAVITY * delta
		var flying := global_position.y + _lift * delta
		if flying > rest.level and absf(_speed) > 9.0:
			global_position.y = flying
			_airborne = flying - rest.level > 0.18
		else:
			var drop := rise - _lift
			if _airborne and drop > 2.5:
				_sway_rate.x -= minf(drop * 0.09, 0.9)
				Sfx.play_at("impact", global_position, 2.0)
				driver.add_shake(minf(drop * 0.05, 0.4))
			_airborne = false
			_lift = rise
			global_position.y = rest.level
	var lean := _slope.z
	_slope = _slope.lerp(rest.slope, 1.0 - exp(-(2.0 if _airborne else 14.0) * delta))
	if kind == Kind.BIKE:
		_slope.z = lean


func _float(before: Vector3, pull: float) -> void:
	var p := global_position
	if world.height(p.x, p.z) > JungleWorld.WATER - 0.1:
		# Encalhou: volta de leve para a água.
		_crash(absf(_speed), p)
		global_position = before
		_speed *= -0.25
		_slip = 0.0
	global_position.y = JungleWorld.WATER
	var wave := sin(Time.get_ticks_msec() * 0.002) * 0.035
	model.rotation = model.rotation.lerp(Vector3(absf(_speed) * 0.004 + pull * 0.006, 0, wave + _yaw_rate * absf(_speed) * 0.012), 0.08)


## `lost` é a velocidade perdida de uma vez contra um obstáculo.
func _crash(lost: float, at: Vector3) -> void:
	if lost < SAFE_IMPACT or _crash_cd > 0.0:
		return
	_crash_cd = 0.6
	_sway_rate.x -= 0.6
	Sfx.play_at("crack", at, 4.0)
	driver.add_shake(minf(lost * 0.03, 0.5))
	take_damage(minf((lost - SAFE_IMPACT) * 5.0, max_health * 0.25), at)


## Derruba o que é frágil e atropela soldados. Os infectados tratam disso sozinhos.
func _run_over() -> void:
	if absf(_speed) < 1.0:
		return
	var ahead := -global_basis.z * signf(_speed)
	var heavy := kind in [Kind.TRUCK, Kind.APC]
	for it in _in_the_way(ahead):
		if it is Crushable:
			it.crush(ahead)
			driver.add_shake(0.2)
			if it.tall and not heavy:
				_crash(absf(_speed) * 0.6, it.global_position)
				_speed *= 0.4
			else:
				_speed *= 0.9 if heavy else 0.8
		elif it is Enemy and not it is Infected and absf(_speed) > RUN_OVER:
			it.take_damage(absf(_speed) * 22.0, global_position)
			_speed *= 0.95
			Sfx.play_at("body", it.global_position, 4.0)
			var kills: Array[bool] = [not it.is_alive()]
			hit_result.emit(kills)


## O giro sobe e cai a cada marcha.
func _tune_engine(throttle: float) -> void:
	var pace := clampf(velocity.length() / SPEEDS[kind], 0.0, 1.0)
	if kind in [Kind.DRONE, Kind.BOAT]:
		_sound.pitch_scale = (1.65 if kind == Kind.DRONE else 0.8) + pace * 0.65
		return
	var gear := fmod(minf(pace * 3.7, 3.7), 1.0)
	var goal := (1.0 if kind == Kind.BIKE else 0.75) + pace * 0.25 + gear * 0.4 + absf(throttle) * 0.12
	_sound.pitch_scale = lerpf(_sound.pitch_scale, goal, 0.2)


func _survey() -> void:
	contacts.clear()
	for obj: Node3D in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("armor"):
		if obj is Armor and obj.team == team:
			continue
		var at := obj.global_position + Vector3.UP
		if global_position.distance_to(at) > 155:
			continue
		var q := PhysicsRayQueryParameters3D.create(center(), at, Game.LAYER_SIGHT, [get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			contacts.append(obj)


func _build() -> void:
	var size := Vector3(2, 1.55, 4)
	var rubber := Color("171b1c")
	match kind:
		Kind.DRONE:
			size = Vector3(1.4, 0.58, 1.4)
			engine_pos = Vector3(0, 0.55, 0.3)
			Kit.box(model, Vector3(0.5, 0.26, 0.66), Vector3.UP * 0.45, DARK)
			Kit.box(model, Vector3(0.26, 0.23, 0.25), Vector3(0, 0.29, -0.32), GLASS)
			for x in [-1, 1]:
				Kit.box(model, Vector3(0.09, 0.08, 1.85), Vector3.UP * 0.48, PAINT, Vector3(0, x * PI / 4, 0))
				for z in [-1, 1]:
					var hub := Kit.cylinder(model, 0.1, 0.1, 0.18, Vector3(x * 0.6, 0.56, z * 0.6), DARK)
					_rotors.append(Kit.box(hub, Vector3(0.92, 0.03, 0.09), Vector3.UP * 0.11, rubber))
		Kind.BOAT:
			size = Vector3(2.4, 1.2, 5.6)
			engine_pos = Vector3(0, 0.65, 2.65)
			Kit.loft(model, [Kit.hexagon(-3.5, 0.1, 0.14, 0.68), Kit.hexagon(-1.6, 1.3, 0.55, 0.26), Kit.hexagon(2.65, 1.18, 0.55, 0.26)], Vector3.ZERO, Color("38484d"))
			Kit.box(model, Vector3(1.6, 0.78, 1.3), Vector3(0, 1, 0.7), PAINT)
			Kit.box(model, Vector3(1.55, 0.45, 0.15), Vector3(0, 1.6, 0.12), GLASS, Vector3(0.32, 0, 0))
			Kit.box(model, Vector3(0.68, 1, 0.5), engine_pos, DARK)
		Kind.BIKE:
			size = Vector3(0.76, 1.18, 2.3)
			engine_pos = Vector3(0, 0.54, 0.24)
			Kit.box(model, Vector3(0.46, 0.52, 1.5), Vector3.UP * 0.65, PAINT)
			Kit.box(model, Vector3(0.38, 0.16, 0.85), Vector3(0, 0.96, 0.32), DARK)
			Kit.box(model, Vector3(0.85, 0.08, 0.1), Vector3(0, 1.18, -0.6), DARK)
			for z in [-0.84, 0.84]:
				_wheel(Vector3(0, 0.39, z), 0.39)
				Kit.box(model, Vector3(0.16, 0.87, 0.13), Vector3(0, 0.79, z), DARK, Vector3(-z * 0.34, 0, 0))
		_:
			var jeep := kind == Kind.JEEP
			if not jeep:
				size = Vector3(2.6, 2.2, 6)
			engine_pos = Vector3(0, 1.25, 1.95 if kind == Kind.APC else -size.z * 0.38)
			Kit.box(model, Vector3(size.x, 0.85, size.z), Vector3.UP * 0.91, PAINT)
			Kit.box(model, Vector3(size.x * 0.93, 0.68, 1.55), Vector3(0, 1.63, -size.z * 0.21), GLASS)
			Kit.box(model, Vector3(size.x, 0.12, 1.7), Vector3(0, 2, -size.z * 0.21), PAINT)
			if not jeep:
				Kit.box(model, Vector3(2.45, 1.3, 3.4), Vector3(0, 1.63, 1.16), Color("79765a") if kind == Kind.TRUCK else PAINT)
				for z in [0, 1, 2]:
					Kit.box(model, Vector3(2.5, 1.32, 0.09), Vector3(0, 1.64, z), DARK)
			for side in [-1, 1]:
				for z in ([-1.3, 1.3] if jeep else [-2.0, 0.85, 2.05]):
					_wheel(Vector3(side * size.x * 0.48, 0.48, z), 0.48)
				Kit.box(model, Vector3(0.35, 0.2, 0.08), Vector3(side * 0.7, 1, -size.z / 2), Color("ffdc92"))
				Kit.box(model, Vector3(0.32, 0.16, 0.08), Vector3(side * 0.7, 1, size.z / 2), Color("b12e19"))
	var box := BoxShape3D.new()
	box.size = size
	Kit.collider(self, box, Vector3.UP * (size.y * 0.5 + 0.14))
	turret.position.y = size.y + 0.48
	if armed:
		turret.position.y = 2.55 if kind == Kind.APC else 2.34
		turret.position.z = -1.35 if kind == Kind.BOAT else 0
		Kit.cylinder(turret, 0.11, 0.21, 1.6 if kind == Kind.BOAT else 0.64, Vector3.DOWN * (0.8 if kind == Kind.BOAT else 0.31), DARK)
		Kit.box(gun, Vector3(0.32, 0.28, 0.72), Vector3.ZERO, DARK)
		Kit.cylinder(gun, 0.045, 0.055, 1.15, Vector3(0, 0, -0.9), rubber, Vector3(PI/2, 0, 0))
	gun.add_child(_coax)
	_coax.position.z = -1.48


func _wheel(at: Vector3, radius: float) -> void:
	var node := Node3D.new()
	node.position = at
	model.add_child(node)
	var rot := Vector3(0, 0, PI / 2)
	Kit.cylinder(node, radius, radius, 0.32, Vector3.ZERO, Color("191b19"), rot, 14)
	Kit.cylinder(node, radius * 0.57, radius * 0.57, 0.34, Vector3.ZERO, PAINT, rot, 12)
	# Raios, para se ver a roda girar.
	for i in 2:
		Kit.box(node, Vector3(0.36, radius * 0.95, 0.07), Vector3.ZERO, DARK, Vector3(i * PI / 2, 0, 0))
	_wheels.append({"node": node, "front": at.z < 0.0, "radius": radius})
