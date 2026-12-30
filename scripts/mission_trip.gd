extends Node3D
## Trechos locais em 3D. Entre os dois mapas a rota é abreviada no mapa de operações.
## A cena de destino recebe uma única chegada, sem cobrar o tempo do trajeto.

signal done(skipped: bool)

const Plan := preload("res://scripts/operation_plan.gd")
const Island := preload("res://scripts/island_base.gd")
const Ribbon := preload("res://scripts/trip_overlay.gd")
const Flight := preload("res://scripts/transport_flight.gd")
const DEPARTURE := 7.5
const LANDING := 6.0

var outbound := false
var elapsed := 0.0
var alternate := false
var flight: Flight
var skip_action := "jump"
var _returning := false
var _route: Plan.Route
var _world: World
var _craft: Node3D
var _airframe: Airframe
var _passenger: SoldierBody
var _trail: Array[CPUParticles3D] = []
var _camera := Camera3D.new()
var _overlay := Ribbon.new()
var _sound := AudioStreamPlayer.new()
var _origin := Vector3.ZERO
var _duration := DEPARTURE
var _skip := false
var _skip_delay := 0.0
var _player: Player


func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# Posiciona a cabine antes da câmera e do disparo do jogador.
	process_priority = -1
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func begin(world: World, mission: Mission, plan: Plan, departing: bool) -> void:
	_world = world
	outbound = departing
	_returning = not outbound and world is BaseWorld
	_route = Plan.Route.HELI if _returning else plan.route
	_duration = DEPARTURE if outbound else LANDING
	if world is BaseWorld:
		world.island.team.hide()
		match _route:
			Plan.Route.HELI:
				world.island.heli.hide()
				_origin = world.island.heli.global_position
			Plan.Route.FERRY:
				_load_ferry(world.island.garage[plan.vehicle], plan)
			Plan.Route.PORT:
				_craft = world.island.boat
				_origin = _craft.global_position
				var sailor := Island.soldier(SquadMember.Role.MEDIC)
				sailor.position = Vector3(0.9, 0.7, 1.65)
				sailor.rotation.y = -PI / 2.0
				_craft.add_child(sailor)
				sailor.sit()
			Plan.Route.RUNWAY:
				_craft = world.island.jet
				_origin = _craft.global_position
	elif mission is DesertMission:
		if _route == Plan.Route.HELI:
			_origin = mission.landing()
		else:
			_craft = mission.transport
			_origin = _craft.global_position
			_duration = 3.6
	if _route == Plan.Route.HELI:
		if plan.pilot and plan.index == 0 and not _returning:
			flight = Flight.new(outbound)
			skip_action = "interact"
			if not outbound:
				for i in 16:
					var edge := Vector3(Flight.RADIUS, 0.12, 0).rotated(Vector3.UP, TAU * i / 16)
					World.Night.beacon(self, _origin + edge, Color("55ffad"))
		_airframe = Airframe.new()
		add_child(_airframe)
		_craft = _airframe
		var side := -1.0 if world is BaseWorld else 1.0
		_passenger = Island.soldier(SquadMember.Role.MEDIC)
		_airframe.take_aboard(_passenger, side)
		for role in plan.roles:
			_airframe.take_aboard(Island.soldier(role, plan.gear_for(role)), -side)
		_player = mission.main.player
		_player.board(_airframe.door(side))
	elif _route in [Plan.Route.PORT, Plan.Route.FERRY]:
		_add_trail()
	_craft.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.far = world.view_distance
	_camera.near = 0.04
	add_child(_camera)
	_camera.make_current()
	_sound.stream = Sfx.stream(["rotor", "engine", "jet", "engine"][_route])
	_sound.bus = Settings.EFFECTS
	add_child(_sound)
	_sound.play()
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	layer.add_child(_overlay)
	_overlay.setup(plan, outbound, _returning, flight)
	_update(0.0, 0.0)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(skip_action):
		_skip = true
	elif event.is_action_pressed("camera"):
		if _airframe and _player.at_door():
			_door_view(false)
		elif _airframe and not flight:
			if _door_available():
				_door_view(true)
		else:
			alternate = not alternate
	else:
		return
	get_viewport().set_input_as_handled()


func _door_available() -> bool:
	return not _skip and not _overlay.showing_map() and not (flight and flight.complete)


func _door_view(on: bool) -> void:
	if not flight:
		alternate = on
	_passenger.visible = not on
	_player.door_view(on)
	if not on:
		_camera.make_current()


func _process(delta: float) -> void:
	# Também aceita ações sintéticas, como os controles dos testes.
	if _skip or (not flight and Input.is_action_just_pressed("jump")):
		_skip = true
		# Não entregue ao jogador a mesma tecla que pulou a aproximação.
		_skip_delay += delta
	# O mesmo E usado no embarque pode estar pressionado. Em voo manual só
	# um novo evento em _input pula a viagem.
	elapsed = minf(_duration, elapsed + delta)
	if flight and not flight.complete:
		flight.advance(delta)
		elapsed = minf(elapsed, flight.progress() * _duration)
	var t := elapsed / _duration
	_update(t, delta)
	if _skip_delay >= 0.10 or (not _skip and t >= 1.0):
		set_process(false)
		set_process_input(false)
		_sound.stop()
		if not outbound and not _airframe:
			_craft.global_position = _origin
			_craft.rotation = Vector3.ZERO
			_craft.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
			_craft.reset_physics_interpolation()
		done.emit(_skip)


func _update(t: float, delta: float) -> void:
	var power := 1.0
	match _route:
		Plan.Route.HELI:
			_flight(t, delta)
		Plan.Route.FERRY:
			if outbound:
				_sail(t, true)
			else:
				_drive(t)
				power = 1.0 - t * 0.45
		Plan.Route.PORT:
			_sail(t, false)
		Plan.Route.RUNWAY:
			_launch(t)
			power = 0.7 + minf(t, 0.55)
	_sound.pitch_scale = power
	_sound.volume_db = -7.0 - 30.0 * smoothstep(0.91 if flight else 0.87, 1.0, t)
	_overlay.update_route(t, _skip_delay)
	if _airframe:
		var available := _door_available()
		var requested := _player.door_requested()
		if not available and _player.at_door():
			_door_view(false)
		elif available and requested and not _player.at_door():
			_door_view(true)
		_overlay.show_door_hint = available and not _player.at_door()


func _flight(t: float, delta: float) -> void:
	var p := _origin
	var tilt := 0.0
	if flight:
		p += flight.offset
		tilt = flight.velocity.z * 0.006
		_airframe.rotation.z = lerpf(_airframe.rotation.z, -flight.velocity.x * 0.01, 1 - exp(-5 * delta))
	elif outbound:
		# Primeiro sobe verticalmente para liberar o pátio e os hangares.
		p.y += 44.0 * smoothstep(0.0, 1.0, t)
		p.z -= 115.0 * t * t * t
		tilt = -0.15 * smoothstep(0.1, 0.55, t)
	else:
		var distance := 104.0 if _returning else 82.0
		p.z += distance * pow(1.0 - t, 2.5)
		p.y += 38.0 * (1.0 - smoothstep(0.03, 1.0, t))
		tilt = lerpf(-0.1, 0.12, smoothstep(0.0, 0.45, t)) * (1.0 - smoothstep(0.45, 0.9, t))
	_airframe.position = p
	_airframe.rotation.x = tilt
	_airframe.spin(delta)
	_airframe.wash(_origin.y)
	if flight:
		_camera.fov = 60
		var eye := Vector3(0, 22, 0.1) if alternate else Vector3(0, 7, 14)
		var aim := Vector3.ZERO if alternate else Vector3(0, 1, -7)
		_camera.look_at_from_position(p + eye, p + aim)
	else:
		_camera.fov = 53
		# Na ilha enquadra o navio. No Deserto olha para o acampamento.
		var off := Vector3(12, 5, 11) if _world is BaseWorld else Vector3(-10, 6, 10)
		_camera.look_at_from_position(p + off.rotated(Vector3.UP, 0.36 * (t - 0.5)), p + Vector3.UP * 1.35)


func _drive(t: float) -> void:
	var p := _origin
	p.z += 13.5 * (1.0 - t) * (1.0 - t)
	p.y = _world.height(p.x, p.z)
	_craft.global_position = p
	_craft.rotation.x = atan((_world.height(p.x, p.z - 2) - _world.height(p.x, p.z + 2)) / 4.0)
	for dust in _trail:
		dust.emitting = t < 0.78
	var eye := p + Vector3(-6, 3.6, 8) if alternate else _origin + Vector3(-8, 4, -6)
	_camera.look_at_from_position(eye, p + Vector3.UP * 1.3)


func _sail(t: float, cargo: bool) -> void:
	var p := _origin
	p.z -= (55 if cargo else 38) * t * t
	if not cargo:
		p.x -= 28 * smoothstep(0, 1, t)
	_craft.global_position = p
	_craft.rotation.y = 0 if cargo else atan2(84 * (1 - t), 38)
	_craft.position.y += sin(elapsed * 2.6) * 0.09
	_craft.rotation.z = sin(elapsed * 2.1) * 0.035
	for spray in _trail:
		spray.emitting = t > 0.07
	var at := _craft.global_position
	var eye := at + Vector3(-13, 9, 16) if cargo else at + Vector3(-5, 5, 8)
	if alternate:
		eye = at + (Vector3(10, 5, -14) if cargo else Vector3(4, 5, 7))
	_camera.look_at_from_position(eye, at + Vector3.UP * (1.7 if cargo else 0.8))


func _add_trail() -> void:
	var cargo := _route == Plan.Route.FERRY and outbound
	for sign_x in [-1.0, 1.0]:
		var particles := Fx.puffs(Color("d0eced") if outbound else World.dirt.lightened(0.22), 45, 0.8)
		particles.process_mode = Node.PROCESS_MODE_PAUSABLE
		particles.local_coords = false
		particles.direction = Vector3(sign_x * 0.7, 1, 0.4)
		particles.initial_velocity_min = 0.6
		particles.initial_velocity_max = 1.8
		particles.gravity = Vector3.DOWN * 2.5 if outbound else Vector3.UP * 0.2
		particles.scale_amount_min = 0.18
		particles.scale_amount_max = 0.62 if outbound else 0.85
		particles.position = Vector3(3.5 * sign_x, -0.25, 8) if cargo else Vector3(sign_x, 0.1, 2.2)
		_craft.add_child(particles)
		_trail.append(particles)
		if not outbound:
			# O veículo pertence à missão e continua dirigível após a chegada.
			tree_exiting.connect(particles.queue_free)


func _launch(t: float) -> void:
	var plane := _craft as PlaneBody
	var lift := maxf(t - 0.5, 0.0)
	plane.global_position = _origin + Vector3(0, lift * lift * 260, -295 * t * t)
	plane.rotation.x = 0.25 * smoothstep(0.42, 0.67, t)
	plane.gear.visible = t < 0.65
	plane.burn(0.35 + t * 0.65)
	var off := Vector3(12, 4, 13) if alternate else Vector3(0, 5, 19)
	_camera.look_at_from_position(plane.global_position + off, plane.global_position + Vector3.FORWARD * 2)


## Navio de desembarque com a carga que sai da garagem, no canal ao lado da ilha.
func _load_ferry(vehicle: PatrolVehicle, plan: Plan) -> void:
	_origin = Vector3(46, 0.45, 15)
	_craft = Node3D.new()
	add_child(_craft)
	Kit.slab(_craft, PackedVector2Array([Vector2(-4, 9), Vector2(-4, -7), Vector2(-3, -10),
		Vector2(3, -10), Vector2(4, -7), Vector2(4, 9)]), 2.3, Vector3.ZERO, Island.STEEL)
	Kit.box(_craft, Vector3(7.5, 0.1, 15), Vector3(0, 1.15, 0), Island.WALL)
	for x in [-3.75, 3.75]:
		Kit.box(_craft, Vector3(0.4, 1.2, 16), Vector3(x, 1.65, 0), Island.OLIVE)
		Kit.box(_craft, Vector3(0.45, 0.12, 16), Vector3(x, 2.25, 0), Island.GOLD)
	Kit.box(_craft, Vector3(6, 2, 0.35), Vector3(0, 1.7, -8), Island.OLIVE, Vector3(-0.27, 0, 0))
	Kit.box(_craft, Vector3(6.5, 2.4, 3), Vector3(0, 2.4, 5.7), Island.OLIVE)
	Kit.box(_craft, Vector3(6.1, 0.85, 2.9), Vector3(0, 4, 5.7), Island.GLASS)
	Kit.box(_craft, Vector3(6.8, 0.2, 3.3), Vector3(0, 4.5, 5.7), Island.WHITE)
	Kit.cylinder(_craft, 0.06, 0.11, 3.2, Vector3(1, 6, 5.7), Island.STEEL)
	vehicle.reparent(_craft, false)
	vehicle.position = Vector3(0, 1.2, -1.3)
	vehicle.reset_physics_interpolation()
	var passenger := Island.soldier(SquadMember.Role.MEDIC)
	passenger.position = Vector3(-2.45, 1.2, 2.0)
	_craft.add_child(passenger)
	var roles := plan.roles
	for i in roles.size():
		var soldier := Island.soldier(roles[i], plan.gear_for(roles[i]))
		soldier.position = Vector3(-2.45, 1.2, i * 1.4 - 2.7)
		_craft.add_child(soldier)
