class_name Tank
extends Vehicle
## Tanque: anda acompanhando o relevo, derruba árvores, atropela e atira.
## Quem dirige (jogador ou ArmorAI) só preenche throttle, steer, aim_point e machine_gun.

const SPEED := 11.0
const REVERSE := 6.0
const ACCEL := 7.0
const TURN := 0.95

## De -1 (ré) a 1 (frente).
var throttle := 0.0
## De -1 (direita) a 1 (esquerda).
var steer := 0.0
var speed := 0.0
var paint := Color(0.36, 0.41, 0.27)

var _engine := AudioStreamPlayer3D.new()
var _dust: Array[CPUParticles3D] = []
## Tecla de marcha apertada: 1 (W), -1 (S) ou 0.
var _pressed := 0.0
## 1 se o W anda para a frente do casco, -1 se para a traseira.
var _side := 1.0
var _hull_query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	entry_action = "entrar no tanque"
	has_sight = true
	super()
	var box := BoxShape3D.new()
	box.size = Vector3(3.7, 1.8, 7.2)
	_hull_query.shape = box
	_hull_query.collision_mask = Game.LAYER_WORLD | Game.LAYER_ENEMY | Game.LAYER_PLAYER
	_hull_query.exclude = [get_rid()]
	_engine.stream = Sfx.stream("engine")
	_engine.bus = Settings.EFFECTS
	_engine.unit_size = 9.0
	_engine.max_distance = 180.0
	_engine.position.y = 1.0
	add_child(_engine)
	_engine.play(randf() * 0.5)
	if world:
		_settle(1.0)
		reset_physics_interpolation()


func control(player: Player) -> void:
	# W anda para o lado que o jogador vê. O lado é escolhido ao apertar a tecla e vale até soltar,
	# para que olhar em volta com o tanque andando não inverta a marcha.
	var wish := Input.get_axis("move_back", "move_forward")
	if signf(wish) != _pressed:
		_pressed = signf(wish)
		_side = view_side(player)
	throttle = wish * _side
	steer = Input.get_axis("move_right", "move_left")
	machine_gun = Input.is_action_pressed("machine_gun")
	if Input.is_action_pressed("fire") and fire():
		player.add_shake(0.45)
		player.recoil += Vector2(0, 0.012)


## 1 se o jogador olha para a frente do casco, -1 se para a traseira.
func view_side(player: Player) -> float:
	return -1.0 if cos(player.yaw - global_rotation.y) < 0.0 else 1.0


func _idle() -> void:
	super()
	_pressed = 0.0
	throttle = 0.0
	steer = 0.0


## A escotilha.
func eye() -> Vector3:
	return super() + Vector3(0, 1.6, 0)


func pivot() -> Vector3:
	return super() + Vector3(0, 0.4, 0)


func _physics_process(delta: float) -> void:
	super(delta)
	var goal := throttle * (SPEED if throttle > 0.0 else REVERSE)
	# Girar no lugar é mais lento do que em movimento reto; frear é mais rápido que acelerar.
	goal *= power_factor() * (1.0 - 0.3 * absf(steer))
	if broken_track > 0.0:
		speed = 0.0
		goal = 0.0
		steer = 0.0
	var braking := absf(goal) < absf(speed) or goal * speed < 0.0
	speed = move_toward(speed, goal, ACCEL * (2.0 if braking else 1.0) * delta)
	if steer != 0.0:
		rotate_y(steer * TURN * delta)
	if absf(speed) > 0.05 or steer != 0.0:
		var ahead := -global_basis.z
		var before := global_position
		velocity = ahead * speed
		move_and_slide()
		# Bateu em algo: fica só com a velocidade que virou deslocamento de verdade.
		var moved := (global_position - before).dot(ahead) / delta
		speed = clampf(moved, -absf(speed), absf(speed))
		_settle(1.0 - exp(-11.0 * delta))
		_trample()
	else:
		velocity = Vector3.ZERO

	if driver and absf(speed) > 2.0:
		_make_noise(delta, 40.0)
	_engine.volume_db = lerpf(-14.0, -4.0, absf(speed) / SPEED) + (0.0 if driver or team == Team.ENEMY else -60.0)
	_engine.pitch_scale = lerpf(0.75, 1.5, maxf(absf(speed) / SPEED, absf(steer) * 0.4))
	for d in _dust:
		d.emitting = absf(speed) > 2.0


## Apoia o tanque no relevo: altura pela média e inclinação pela diferença entre as pontas.
func _settle(blend: float) -> void:
	var p := global_position
	var ahead := -global_basis.z * 2.5
	var side := global_basis.x * 1.45
	var front := world.height(p.x + ahead.x, p.z + ahead.z)
	var back := world.height(p.x - ahead.x, p.z - ahead.z)
	var right := world.height(p.x + side.x, p.z + side.z)
	var left := world.height(p.x - side.x, p.z - side.z)
	var level := maxf((front + back) / 2.0, lerpf(world.height(p.x, p.z), (front + back) / 2.0, 0.3))
	global_position.y = lerpf(p.y, level, blend)
	model.rotation = model.rotation.lerp(Vector3(
		atan2(front - back, 5.0), 0.0, atan2(right - left, 2.9)), blend * 0.7)


## Derruba o que é frágil e atropela quem estiver na frente.
func _trample() -> void:
	if absf(speed) < 1.0:
		return
	var ahead := -global_basis.z * signf(speed)
	_hull_query.transform = Transform3D(global_basis, global_position + Vector3(0, 1.1, 0) + ahead * 0.4)
	for found in get_world_3d().direct_space_state.intersect_shape(_hull_query, 12):
		var it: Object = found.collider
		if it is Crushable:
			it.crush(ahead)
			speed *= 0.92
			if driver:
				driver.add_shake(0.18)
		elif it is Enemy and team == Team.PLAYER:
			it.take_damage(500.0, global_position)
			var kills: Array[bool] = [true]
			hit_result.emit(kills)
		elif it is Player and team == Team.ENEMY:
			it.take_damage(200.0, global_position, true)


func _destroy() -> void:
	_engine.stop()
	for d in _dust:
		d.emitting = false
	super()


func _build() -> void:
	var dark := paint.darkened(0.25)
	var track := Color(0.13, 0.13, 0.13)
	var steel := Color(0.24, 0.25, 0.25)
	# Casco
	Kit.box(model, Vector3(2.3, 0.75, 5.8), Vector3(0, 0.95, 0), dark)
	Kit.box(model, Vector3(3.4, 0.42, 5.4), Vector3(0, 1.43, 0.25), paint)
	Kit.box(model, Vector3(3.3, 0.12, 1.5), Vector3(0, 1.32, -2.85), paint, Vector3(-0.42, 0, 0))
	Kit.box(model, Vector3(2.3, 0.12, 1.1), Vector3(0, 0.83, -3.02), dark, Vector3(0.75, 0, 0))
	Kit.box(model, Vector3(2.6, 0.2, 1.7), Vector3(0, 1.7, 2.0), dark)
	for i in 4:
		Kit.box(model, Vector3(2.2, 0.04, 0.12), Vector3(0, 1.82, 1.4 + i * 0.38), steel)
	for s: float in [-1.0, 1.0]:
		# Esteira, com as pontas chanfradas
		Kit.box(model, Vector3(0.62, 0.95, 4.9), Vector3(s * 1.42, 0.55, 0), track)
		Kit.box(model, Vector3(0.6, 0.62, 1.0), Vector3(s * 1.42, 0.72, -2.65), track, Vector3(0.5, 0, 0))
		Kit.box(model, Vector3(0.6, 0.62, 1.0), Vector3(s * 1.42, 0.72, 2.65), track, Vector3(-0.5, 0, 0))
		for i in 6:
			Kit.cylinder(model, 0.36, 0.36, 0.14, Vector3(s * 1.72, 0.42, -2.0 + i * 0.8), dark, Vector3(0, 0, PI / 2.0), 9)
		Kit.box(model, Vector3(0.1, 0.4, 5.2), Vector3(s * 1.74, 1.15, 0.1), paint)
		Kit.box(model, Vector3(0.22, 0.16, 0.1), Vector3(s * 1.2, 1.55, -2.62), Color(0.95, 0.9, 0.7))

	# Torre
	turret.position = Vector3(0, 1.64, 0.1)
	Kit.cylinder(turret, 1.1, 1.15, 0.16, Vector3(0, 0.05, 0), dark, Vector3.ZERO, 12)
	Kit.box(turret, Vector3(2.3, 0.7, 2.3), Vector3(0, 0.46, 0.25), paint)
	Kit.box(turret, Vector3(1.9, 0.6, 0.9), Vector3(0, 0.44, -1.15), paint, Vector3(0.12, 0, 0))
	Kit.box(turret, Vector3(1.9, 0.5, 0.7), Vector3(0, 0.5, 1.7), dark)
	Kit.cylinder(turret, 0.36, 0.4, 0.16, Vector3(-0.55, 0.87, 0.55), dark, Vector3.ZERO, 9)
	Kit.box(turret, Vector3(0.3, 0.22, 0.3), Vector3(0.65, 0.9, -0.25), dark)
	Kit.box(turret, Vector3(0.22, 0.12, 0.02), Vector3(0.65, 0.91, -0.41), Color(0.2, 0.35, 0.45))
	Kit.box(turret, Vector3(0.025, 1.7, 0.025), Vector3(-0.95, 1.6, 1.3), steel)
	if team == Team.ENEMY:
		Kit.box(turret, Vector3(2.34, 0.16, 0.5), Vector3(0, 0.55, 0.9), Color(0.65, 0.1, 0.08))
	else:
		Kit.box(turret, Vector3(2.34, 0.2, 0.3), Vector3(0, 0.55, 0.9), Color(0.9, 0.86, 0.74))

	gun.position = Vector3(0, 0.45, -1.45)
	Kit.box(gun, Vector3(0.6, 0.45, 0.5), Vector3(0, 0, -0.1), dark)
	Kit.cylinder(gun, 0.085, 0.105, 3.4, Vector3(0, 0, -1.9), paint.darkened(0.1), Vector3(-PI / 2.0, 0, 0), 9)
	Kit.cylinder(gun, 0.14, 0.14, 0.5, Vector3(0, 0, -1.9), dark, Vector3(PI / 2.0, 0, 0), 9)
	Kit.box(gun, Vector3(0.3, 0.22, 0.38), Vector3(0, 0, -3.65), dark)
	muzzle.position = Vector3(0, 0, -3.95)
	_coax.position = Vector3(0.38, 0.05, -0.7)
	gun.add_child(_coax)
	Kit.box(gun, Vector3(0.07, 0.07, 0.5), Vector3(0.38, 0.05, -0.4), steel)

	var hull := BoxShape3D.new()
	hull.size = Vector3(3.5, 1.3, 6.3)
	Kit.collider(self, hull, Vector3(0, 1.0, 0))
	var top := BoxShape3D.new()
	top.size = Vector3(2.3, 0.8, 2.9)
	Kit.collider(self, top, Vector3(0, 2.05, 0.2))

	for s: float in [-1.0, 1.0]:
		var d := Fx.puffs(World.dirt.lightened(0.18), 16, 1.1)
		d.position = Vector3(s * 1.4, 0.3, 3.0)
		d.scale_amount_min = 0.4
		d.scale_amount_max = 1.2
		d.initial_velocity_max = 1.2
		d.spread = 60.0
		add_child(d)
		_dust.append(d)
