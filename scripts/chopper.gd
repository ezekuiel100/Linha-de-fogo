class_name Chopper
extends Aircraft
## Helicóptero de combate: voo assistido, metralhadora no nariz, foguetes e iscas.
## Quem dirige (jogador ou ChopperAI) só preenche move, heading, aim_point e os gatilhos.

## Bateu em algo com força.
signal bumped

const SPEED := 32.0
const SURGE := 1.45
const BACK := 17.0
const SIDE := 22.0
const CLIMB := 12.0
const ACCEL := 19.0
const TURN := 2.1
## Altura máxima acima do terreno.
const CEILING := 62.0
const ROCKETS := 12
const ROCKET_SPEED := 95.0
## Alcance: além dele, o foguete se perde.
const ROCKET_RANGE := 160.0
const ROCKET_GAP := 0.16
const ROCKET_RELOAD := 1.3
## Batida mais lenta do que isso não machuca.
const SAFE_IMPACT := 7.0

## Comandos de -1 a 1: x direita, y subida, z frente.
var move := Vector3.ZERO
var heading := 0.0
var fire_rockets := false
var rocket_damage := 130.0

var rockets := ROCKETS
## Fica no chão enquanto a equipe desce.
var unloading := false
## Área de voo, em (x, z). Vazia, vale o limite do mapa.
var area := Rect2()
var paint := Color(0.3, 0.35, 0.27)

var _airframe: Airframe
var _cockpit := Node3D.new()
var _sound := AudioStreamPlayer3D.new()
var _rocket_cd := 0.0
var _rocket_refill := 0.0
var _side := 1.0
var _bump_cd := 0.0
var _power := 0.0


func _ready() -> void:
	entry_action = "entrar no helicóptero"
	hull_name = "FUSELAGEM"
	directional = false
	bulletproof = false
	repair_rate = 32.0
	turn_rate = 3.5
	pitch_rate = 3.0
	pitch_min = -1.3
	pitch_max = 0.45
	yaw_limit = 2.2
	mg_range = 170.0
	mg_heat = 0.034
	chase = 13.0
	exits = [Vector3(-2.6, 0, -0.5), Vector3(2.6, 0, -0.5), Vector3(0, 0, -5.5)]
	super()
	# Diferente do tanque, o terreno também é obstáculo.
	collision_mask = Game.LAYER_SIGHT | Game.LAYER_VEHICLE
	heading = rotation.y
	_sound.stream = Sfx.stream("rotor")
	_sound.bus = Settings.EFFECTS
	_sound.unit_size = 14.0
	_sound.max_distance = 400.0
	_sound.position.y = 3.0
	_sound.volume_db = -60.0
	add_child(_sound)
	_sound.play()


func control(player: Player) -> void:
	move = Vector3(Input.get_axis("move_left", "move_right"),
		Input.get_axis("crouch", "jump"), Input.get_axis("move_back", "move_forward"))
	if unloading:
		move = Vector3.ZERO
	heading = player.yaw
	wants_surge = Input.is_action_pressed("sprint") and not unloading
	machine_gun = Input.is_action_pressed("fire")
	fire_rockets = Input.is_action_pressed("aim")
	if Input.is_action_just_pressed("grenade"):
		drop_flares()


## Sem piloto, desce e pousa sozinho.
func _idle() -> void:
	super()
	move = Vector3(0, -1, 0)
	wants_surge = false
	fire_rockets = false


func eye() -> Vector3:
	return _cockpit.get_global_transform_interpolated().origin


func pivot() -> Vector3:
	return get_global_transform_interpolated().origin + Vector3(0, 3.2, 0)


func view_roll() -> float:
	return model.rotation.z * 0.45


func show_inside(on: bool) -> void:
	_cockpit.visible = on
	_airframe.nose.visible = not on


## O soldado senta na porta por onde entrou.
func take_aboard(ally: Ally) -> void:
	_airframe.take_aboard(ally.give_body(), signf(to_local(ally.global_position).x))


func has_passengers() -> bool:
	return not _airframe.passengers.is_empty()


## Um soldado salta da porta e corre até `shelter`, contornando o nariz se ele ficar do outro lado.
func let_off(shelters: Array[Vector3]) -> Ally:
	var seat := _airframe.let_off()
	var side := signf(seat.x)
	var ally := Ally.new()
	ally.position = to_global(Vector3(side * 1.6, 0.5, seat.z))
	ally.rotation.y = rotation.y - side * PI / 2.0
	var shelter := shelters[0]
	for s in shelters:
		if to_local(s).x * side > to_local(shelter).x * side:
			shelter = s
	ally.route = [to_global(Vector3(side * 2.8, 0, seat.z))]
	if to_local(shelter).x * side < 2.8:
		ally.route.append(to_global(Vector3(side * 2.8, 0, -5.4)))
		ally.route.append(to_global(Vector3(-side * 2.8, 0, -5.4)))
	var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map, ally.route[-1], shelter, true)
	ally.route.append_array(path.slice(1) if path.size() > 1 else PackedVector3Array([shelter]))
	return ally


func leave_block() -> String:
	return "" if landed else "Pouse para sair"


func center() -> Vector3:
	return global_position + Vector3(0, 1.7, 0)


func fire() -> bool:
	return false


func _physics_process(delta: float) -> void:
	super(delta)
	if not alive:
		return
	_bump_cd = maxf(_bump_cd - delta, 0.0)
	_fly(delta)
	_update_rockets(delta)
	_power = move_toward(_power, 1.0 if driver or team == Team.ENEMY or not landed else 0.0, delta * 0.8)
	_airframe.spin(delta, _power)
	if landed and _power < 0.5:
		_airframe.still()
	else:
		_airframe.wash(global_position.y - altitude)
	_sound.volume_db = lerpf(-60.0, -2.0 if driver else 4.0, sqrt(_power))
	_sound.pitch_scale = 0.9 + 0.12 * _power + 0.1 * Vector2(velocity.x, velocity.z).length() / SPEED
	if driver:
		_make_noise(delta, 75.0)


func _fly(delta: float) -> void:
	altitude = _altitude()
	landed = altitude < 0.35 and move.y <= 0.0
	var facing := Basis(Vector3.UP, rotation.y)
	var wish := Vector3.ZERO
	var turn := 0.0
	if not landed:
		# Diagonal não é mais rápida do que ir reto.
		var stick := Vector2(move.x, move.z).limit_length(1.0)
		wish = facing * Vector3(stick.x * SIDE, 0, -stick.y * (SPEED if stick.y > 0.0 else BACK))
		if surging:
			wish *= SURGE
		turn = clampf(angle_difference(rotation.y, heading) * 4.0, -TURN, TURN)
		rotate_y(turn * delta)
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wish * power_factor(), ACCEL * (3.0 if landed else (1.7 if surging else 1.0)) * delta)
	var climb := move.y * CLIMB
	if climb < 0.0:
		# Freia perto do chão: todo pouso é suave.
		climb = maxf(climb, -(altitude * 0.9 + 0.8))
	if altitude > CEILING:
		climb = minf(climb, (CEILING - altitude) * 0.8)
	if flat.length() > 8.0:
		climb = maxf(climb, _terrain_assist(flat))
	velocity = Vector3(flat.x, 0.0 if landed else move_toward(velocity.y, climb, 20.0 * delta), flat.z)
	_keep_inside()

	var before := velocity
	move_and_slide()
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var impact := -before.dot(hit.get_normal())
		if impact > SAFE_IMPACT and _bump_cd <= 0.0:
			_bump_cd = 0.5
			velocity += hit.get_normal() * impact * 0.5
			take_damage((impact - SAFE_IMPACT) * 9.0, hit.get_position())
			Sfx.play_at("crack", hit.get_position(), 4.0)
			bumped.emit()

	# O corpo inclina conforme o movimento, como num helicóptero de verdade.
	var local := facing.inverse() * velocity
	var tilt := Vector3(local.z / SPEED * 0.24, 0, -local.x / SIDE * 0.26 + turn / TURN * 0.16)
	if landed:
		tilt = Vector3.ZERO
	model.rotation = model.rotation.lerp(tilt, 1.0 - exp(-3.5 * delta))


func _altitude() -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1, 0),
		global_position - Vector3(0, 90, 0), Game.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return global_position.y - hit.position.y if hit else 90.0


## Sobe sozinho quando há um morro logo adiante; as árvores ficam por conta do piloto.
func _terrain_assist(flat: Vector3) -> float:
	var top := -INF
	for t: float in [0.35, 0.8, 1.3]:
		var p := global_position + flat * t
		top = maxf(top, world.chopper_height(p.x, p.z))
	return (top + 4.0 - global_position.y) * 1.8


## O limite do mapa freia aos poucos, sem parede.
func _keep_inside() -> void:
	var zone := area if area.has_area() else Rect2(-world.limit, -world.limit, world.limit * 2.0, world.limit * 2.0)
	var middle := Vector3(zone.get_center().x, 0, zone.get_center().y)
	var reach := Vector3(zone.size.x, 0, zone.size.y) / 2.0
	for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		var at := global_position[axis] - middle[axis]
		var over := absf(at) - (reach[axis] - 6.0)
		if over > 0.0 and velocity[axis] * at > 0.0:
			velocity[axis] = lerpf(velocity[axis], 0.0, clampf(over / 6.0, 0.0, 1.0))


func _update_rockets(delta: float) -> void:
	_rocket_cd = maxf(_rocket_cd - delta, 0.0)
	if fire_rockets and rockets > 0 and _rocket_cd <= 0.0:
		_rocket_cd = ROCKET_GAP
		_rocket_refill = -1.0 # só recarrega depois de um tempo sem atirar
		rockets -= 1
		_launch_rocket()
	elif rockets < ROCKETS:
		_rocket_refill += delta
		if _rocket_refill >= ROCKET_RELOAD:
			_rocket_refill = 0.0
			rockets += 1


func _launch_rocket() -> void:
	_side = -_side
	var from := model.to_global(Vector3(_side * 1.9, 0.78, -0.9))
	var ahead := -model.global_basis.z
	var dir := from.direction_to(aim_point)
	# Os tubos são fixos: só corrigem um pouco para os lados.
	if ahead.angle_to(dir) > 0.6:
		dir = ahead.slerp(dir, 0.6 / ahead.angle_to(dir))
	dir = (dir + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 0.009).normalized()
	var r := Shell.launch(from, dir * ROCKET_SPEED, rocket_damage, self, Shell.Kind.ROCKET)
	r.radius = 5.5
	r.life = ROCKET_RANGE / ROCKET_SPEED
	r.splash = rocket_damage
	r.landed.connect(func(kills: Array[bool]) -> void: hit_result.emit(kills))
	Fx.root.flash(from)
	Sfx.play_at("rocket", from, 0.0, 250.0)
	if driver:
		driver.add_shake(0.12)


## Atingido de morte, cai girando e explode no chão.
func _destroy() -> void:
	collision_mask = Game.LAYER_WORLD
	velocity.y = maxf(velocity.y, 1.5)
	super()


func _fall(delta: float) -> void:
	_fall_t += delta
	velocity.y -= 11.0 * delta
	velocity.x *= 1.0 - 0.5 * delta
	velocity.z *= 1.0 - 0.5 * delta
	rotate_y(4.2 * minf(_fall_t + 0.3, 1.0) * delta)
	model.rotation = model.rotation.lerp(Vector3(-0.35, 0, 0.45), 1.0 - exp(-1.5 * delta))
	_airframe.spin(delta, 0.6)
	move_and_slide()
	if get_slide_collision_count() > 0 or _fall_t > 7.0:
		_falling = false
		_smoke.emitting = false
		_sound.stop()
		_airframe.still()
		_burn()


func _wreck() -> void:
	for body: SoldierBody in _airframe.passengers.values():
		body.hide()
	_airframe.rotor.rotation = Vector3(0.12, 0.6, -0.1)


func _build() -> void:
	_airframe = Airframe.new(paint, true)
	if team == Team.ENEMY:
		_airframe.stripe = Color(0.65, 0.1, 0.08)
	model.add_child(_airframe)
	var dark := Color(0.13, 0.14, 0.14)

	# Metralhadora sob o nariz; as peças ficam presas à torre, que gira.
	turret.position = Vector3(0, 0.62, -3.0)
	Kit.cylinder(turret, 0.2, 0.26, 0.2, Vector3(0, 0, 0), dark)
	gun.position = Vector3(0, -0.14, 0)
	Kit.box(gun, Vector3(0.24, 0.2, 0.5), Vector3(0, 0, 0), dark)
	for x: float in [-0.05, 0.05]:
		Kit.cylinder(gun, 0.03, 0.035, 1.1, Vector3(x, 0, -0.7), dark, Vector3(-PI / 2.0, 0, 0), 6)
	muzzle.position = Vector3(0, 0, -1.3)
	_coax.position = muzzle.position
	gun.add_child(_coax)

	# Interior visto pelo piloto: a origem é a altura dos olhos.
	_cockpit.position = Vector3(0, 2.02, -2.2)
	_cockpit.visible = false
	model.add_child(_cockpit)
	var frame := paint.darkened(0.45)
	# Painel baixo e estreito, para sobrar visão do chão no ataque e no pouso.
	Kit.box(_cockpit, Vector3(1.05, 0.2, 0.2), Vector3(0, -0.98, -0.92), dark)
	Kit.box(_cockpit, Vector3(1.1, 0.04, 0.3), Vector3(0, -0.86, -0.94), frame, Vector3(0.12, 0, 0))
	for i in 4:
		var glow := Color(0.35, 0.85, 0.5) if i != 2 else Color(0.95, 0.65, 0.2)
		Kit.box(_cockpit, Vector3(0.15, 0.1, 0.02), Vector3(-0.33 + i * 0.22, -0.97, -0.81), glow).material_override = Kit.mat(glow.darkened(0.35), 0.7)
	for s: float in [-1.0, 1.0]:
		Kit.box(_cockpit, Vector3(0.05, 1.7, 0.05), Vector3(s * 1.12, -0.1, -0.95), frame, Vector3(-0.32, 0, s * 0.1))
		Kit.box(_cockpit, Vector3(0.05, 0.05, 1.5), Vector3(s * 1.12, -0.86, -0.3), frame)
	Kit.box(_cockpit, Vector3(2.1, 0.09, 0.12), Vector3(0, 0.62, -0.72), frame)
	Kit.box(_cockpit, Vector3(2.1, 0.06, 1.0), Vector3(0, 0.6, -0.15), frame)

	var hull := BoxShape3D.new()
	hull.size = Vector3(2.4, 2.9, 6.0)
	Kit.collider(self, hull, Vector3(0, 1.45, -0.7))
	var boom := BoxShape3D.new()
	boom.size = Vector3(0.7, 1.2, 4.8)
	Kit.collider(self, boom, Vector3(0, 2.4, 4.6))
	var disc := CylinderShape3D.new()
	disc.radius = 3.6
	disc.height = 0.3
	Kit.collider(self, disc, Vector3(0, 3.35, 0.1))
