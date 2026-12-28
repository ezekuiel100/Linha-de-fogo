class_name PatrolVehicle
extends Vehicle

enum Kind { JEEP, TRUCK, APC, BIKE, DRONE, BOAT }
const LABELS := ["Jipe", "Caminhão", "Blindado", "Moto", "Drone", "Lancha"]
const SPEEDS := [23.0, 16.0, 14.0, 32.0, 25.0, 21.0]
const HP := [310, 410, 820, 140, 95, 420]
const PAINT := Color("546040")
const DARK := Color("202628")
const GLASS := Color("294554")

var kind := Kind.JEEP
var armed := false
var contacts: Array[Node3D] = []
var _passengers: Array[SquadMember] = []
var _speed := 0.0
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
	super()
	_home = global_transform
	if kind == Kind.DRONE:
		exits.push_front(Vector3.ZERO)
	_sound.stream = Sfx.stream("engine")
	_sound.bus = Settings.EFFECTS
	_sound.unit_size = 6
	add_child(_sound)


func boarded(player: Player) -> void:
	_operator = player.global_transform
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
	velocity = Vector3.ZERO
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


func control(_player: Player) -> void:
	machine_gun = armed and (Input.is_action_pressed("fire") or Input.is_action_pressed("machine_gun"))


func status() -> String:
	var info := "%d km/h" % (velocity.length() * 3.6)
	if kind == Kind.DRONE:
		return info + Settings.hint("   {jump} / {crouch}") + "   •   %d contatos" % contacts.size()
	if kind in [Kind.APC, Kind.TRUCK]:
		info += "   %d a bordo" % _passengers.size()
	if armed:
		info += "   Travada" if overheated else "   MG %d%%" % (heat * 100)
	return info


func _physics_process(delta: float) -> void:
	super(delta)
	if not driver:
		return
	var throttle := Input.get_axis("move_back", "move_forward")
	var steer := Input.get_axis("move_right", "move_left")
	var top: float = SPEEDS[kind] * power_factor()
	if kind == Kind.DRONE:
		rotation.y = driver.yaw
		var climb := Input.get_axis("crouch", "jump")
		velocity = global_basis * Vector3(-steer, climb * 0.65, -throttle).limit_length() * top
		move_and_slide()
		global_position.y = clampf(global_position.y, world.height(global_position.x, global_position.z) + 0.25, 95)
		for rotor in _rotors:
			rotor.rotate_y(delta * 42)
		_scan -= delta
		if _scan <= 0:
			_scan = 0.3
			_survey()
	else:
		var target := throttle * (top if throttle > 0 else top * 0.4)
		_speed = move_toward(_speed, target, delta * (16 if throttle == 0 else top * 0.65))
		rotate_y(steer * delta * (2.2 if kind == Kind.BIKE else 1.35))
		velocity = -global_basis.z * _speed
		var before := global_position
		move_and_slide()
		var p := global_position
		if kind == Kind.BOAT:
			if world.height(p.x, p.z) > JungleWorld.WATER - 0.1:
				global_position = before
				_speed = 0
			global_position.y = JungleWorld.WATER
			model.rotation.z = sin(Time.get_ticks_msec() * 0.002) * 0.035
		else:
			global_position.y = world.height(p.x, p.z)
			var f := p - global_basis.z
			model.rotation.x = atan(world.height(f.x, f.z) - global_position.y)
			if kind == Kind.BIKE:
				model.rotation.z = lerpf(model.rotation.z, steer * _speed * 0.012, delta * 6)
		velocity = (global_position - before) / delta
		for member in _passengers:
			member.global_position = center()
		_make_noise(delta, 38)
	_sound.pitch_scale = (1.65 if kind == Kind.DRONE else 0.8) + velocity.length() / SPEEDS[kind] * 0.65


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
	var rot := Vector3(0, 0, PI / 2)
	Kit.cylinder(model, radius, radius, 0.32, at, Color("191b19"), rot, 14)
	Kit.cylinder(model, radius * 0.57, radius * 0.57, 0.34, at, PAINT, rot, 12)
