class_name Tank
extends Vehicle
## Tanque: anda acompanhando o relevo, derruba árvores, atropela e atira.
## Quem dirige (jogador ou ArmorAI) só preenche throttle, steer, aim_point e machine_gun.

const SPEED := 11.0
const REVERSE := 6.0
const ACCEL := 7.0
const TURN := 0.95
## Quanto o giro do casco ganha por segundo: são quarenta toneladas.
const TURN_ACCEL := 3.2
## Apoio no terreno: metade da largura e do comprimento entre as rodas.
const REACH := Vector2(1.45, 2.5)

## `damage` multiplica o dano do canhão; o resto é do projétil.
const LOADS: Array[Dictionary] = [
	{"title": "EXPLOSIVA", "damage": 0.8, "speed": 120.0, "radius": 6.5, "splash": 170.0},
	{"title": "PERFURANTE", "damage": 1.25, "speed": 175.0, "radius": 2.5, "splash": 70.0},
]
## Trocar a munição já carregada custa esta parte da recarga.
const SWAP_COST := 0.6
const SIDES := ["FRENTE: BLINDAGEM FORTE", "LATERAL: DANO MAIOR", "TRASEIRA: DANO MÁXIMO"]

## De -1 (ré) a 1 (frente).
var throttle := 0.0
## De -1 (direita) a 1 (esquerda).
var steer := 0.0
var speed := 0.0
var paint := Color(0.36, 0.41, 0.27)
## Munição escolhida, como posição em LOADS. Os inimigos usam só o tiro comum.
var load_type := 0
## Onde pegou o último tiro num blindado, para o aviso perto da mira.
var report := ""
var report_left := 0.0

var _engine := AudioStreamPlayer3D.new()
var _dust: Array[CPUParticles3D] = []
## Tecla de marcha apertada: 1 (W), -1 (S) ou 0.
var _pressed := 0.0
## 1 se o W anda para a frente do casco, -1 se para a traseira.
var _side := 1.0
var _turning := 0.0


func _ready() -> void:
	entry_action = "entrar no tanque"
	has_sight = true
	has_smoke = true
	super()
	_set_ram(Vector3(3.7, 1.8, 7.2))
	if team == Team.PLAYER:
		choose_load(0)
		reload_left = 0.0
		# Folga para mirar para baixo mesmo com o nariz numa rampa.
		pitch_min = -0.52
	_engine.stream = Sfx.stream("engine")
	_engine.bus = Settings.EFFECTS
	_engine.unit_size = 9.0
	_engine.max_distance = 180.0
	_engine.position.y = 1.0
	add_child(_engine)
	_engine.play(randf() * 0.5)
	if world:
		_settle(1.0)
		model.rotation = _slope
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
	if Input.is_action_just_pressed("weapon_1"):
		choose_load(0)
	elif Input.is_action_just_pressed("weapon_2"):
		choose_load(1)
	elif Input.is_action_just_pressed("weapon_swap"):
		choose_load(1 - load_type)
	if Input.is_action_just_pressed("grenade"):
		deploy_smoke(player.yaw)
	if Input.is_action_pressed("fire") and fire():
		player.add_shake(0.45)
		player.recoil += Vector2(0, 0.012)


## Põe outra munição no canhão. Devolve se mudou.
func choose_load(index: int) -> bool:
	shell_speed = LOADS[index].speed
	if index == load_type:
		return false
	load_type = index
	reload_left = maxf(reload_left, reload_time * SWAP_COST)
	Sfx.play("swap", -4.0)
	return true


func fire() -> bool:
	if not super():
		return false
	# O coice empurra o casco para o lado oposto ao do cano.
	var kick := (global_basis.inverse() * barrel_dir()) * 0.5
	_sway_rate += Vector2(-kick.z, kick.x)
	return true


func _load_shell(shell: Shell) -> void:
	if team != Team.PLAYER:
		return
	var kind := LOADS[load_type]
	shell.damage *= kind.damage
	shell.radius = kind.radius
	shell.splash = kind.splash
	shell.landed.connect(func(_kills: Array[bool]) -> void:
		if shell.struck and shell.struck.directional and shell.struck.alive:
			report = SIDES[shell.struck.last_side]
			report_left = 1.8)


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
	report_left = maxf(report_left - delta, 0.0)
	var goal := throttle * (SPEED if throttle > 0.0 else REVERSE)
	# Girar no lugar é mais lento do que em movimento reto; frear é mais rápido que acelerar.
	goal *= power_factor() * (1.0 - 0.3 * absf(steer))
	# Ladeira acima pesa; abaixo, ajuda um pouco.
	goal *= clampf(1.0 - 0.9 * sin(_slope.x) * signf(goal), 0.55, 1.12)
	if broken_track > 0.0:
		speed = 0.0
		goal = 0.0
		steer = 0.0
	var braking := absf(goal) < absf(speed) or goal * speed < 0.0
	var was := speed
	speed = move_toward(speed, goal, ACCEL * (2.0 if braking else 1.0) * delta)
	_turning = move_toward(_turning, steer * TURN, TURN_ACCEL * (2.0 if steer * _turning <= 0.0 else 1.0) * delta)
	if _turning != 0.0:
		rotate_y(_turning * delta)
	if absf(speed) > 0.05 or _turning != 0.0:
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
	var pull := clampf((speed - was) / delta, -18.0, 18.0)
	_spring(delta, Vector2(pull * 0.0035, -_turning * speed * 0.004))

	if driver and absf(speed) > 2.0:
		_make_noise(delta, 40.0)
	_engine.volume_db = lerpf(-14.0, -4.0, absf(speed) / SPEED) + (0.0 if driver or team == Team.ENEMY else -60.0)
	_engine.pitch_scale = lerpf(0.75, 1.5, maxf(absf(speed) / SPEED, absf(steer) * 0.4))
	for d in _dust:
		d.emitting = absf(speed) > 2.0


## Apoia o tanque no relevo: altura pela média e inclinação pela diferença entre as pontas.
func _settle(blend: float) -> void:
	var rest := _read_ground(REACH)
	global_position.y = lerpf(global_position.y, rest.level, blend)
	_slope = _slope.lerp(rest.slope, blend * 0.7)


## Derruba o que é frágil e atropela quem estiver na frente.
func _trample() -> void:
	if absf(speed) < 1.0:
		return
	var ahead := -global_basis.z * signf(speed)
	for it in _in_the_way(ahead):
		if it is Crushable:
			it.crush(ahead)
			speed *= 0.92
			_sway_rate.x += 0.12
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
