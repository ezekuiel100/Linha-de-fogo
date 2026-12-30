class_name Jet
extends Aircraft
## Avião a jato: o nariz persegue o olhar, com canhão, mísseis guiados e operação no porta-aviões.
## Quem pilota (jogador ou JetAI) só preenche wish_dir, throttle, slide, aim_point e os gatilhos.

const SLOW := 75.0
const CRUISE := 120.0
const FAST := 190.0
## Curva máxima, em radianos por segundo.
const TURN := 1.05
## Curva fechada do impulso: vira mais e gasta velocidade.
const SURGE := 1.6
const SLIDE := 32.0
const CEILING := 620.0
## Altura mínima que o piloto automático mantém sobre o mar e o relevo.
const CLEARANCE := 9.0
const MAX_PITCH := 1.25
const MISSILES := 4
const MISSILE_RELOAD := 9.0
const LOCK_TIME := 0.8
const LOCK_RANGE := 950.0
const LOCK_CONE := 0.2
## Alvos quase na mira atraem um pouco os tiros do canhão.
const GUN_ASSIST := 0.035
const LAUNCH_ACCEL := 42.0
const LANDING_SPEED := 62.0
## Batida mais lenta do que isso não machuca.
const SAFE_IMPACT := 8.0

enum Phase { PARKED, LAUNCH, FLYING, LANDING, ROLL }

var phase := Phase.PARKED
var wish_dir := Vector3.FORWARD
## De -1 (freio) a 1 (potência máxima).
var throttle := 0.0
## De -1 a 1: escorrega para os lados sem virar o nariz.
var slide := 0.0
var speed := 0.0
## Quanto vira e corre em relação ao caça do jogador.
var agility := 1.0
var pace := 1.0
var heavy := false
## Os inimigos são maiores do que o natural, para se ver e acertar de longe.
var size := 1.0
var paint := Color(0.42, 0.47, 0.52)
var stripe := Color(0.93, 0.7, 0.2)

var missiles := MISSILES
var missile_damage := 260.0
var missile_speed := 250.0
var missile_turn := 1.5
## Alvo na mira dos mísseis e quanto já está travado, de 0 a 1.
var lock_target: Armor
var lock := 0.0

var can_launch := true
## Onde pode pousar; sem ele, não há aviso de pouso.
var runway: Carrier
## Saiu da área de combate: o avião volta sozinho.
var returning := false

var _body: PlaneBody
var _cockpit: Node3D
var _sound := AudioStreamPlayer3D.new()
var _rate := Vector2.ZERO
var _bank := 0.0
var _power := 0.0
var _lock_think := 0.0
var _missile_refill := 0.0
var _path := Curve3D.new()
var _path_at := 0.0
var _bump_cd := 0.0
var _spin := 1.0


func _ready() -> void:
	entry_action = "entrar no caça"
	hull_name = "FUSELAGEM"
	directional = false
	bulletproof = false
	repair_rate = 26.0
	turn_rate = 3.0
	pitch_rate = 3.0
	yaw_limit = 0.06
	pitch_min = -0.06
	pitch_max = 0.06
	mg_range = 620.0
	mg_interval = 0.065
	mg_armor_damage = 13.0
	mg_spread = 0.004
	mg_heat = 0.03
	mg_tracer = Vector2(900.0, 0.09)
	look_range = 1500.0
	chase = 19.0
	exits = [Vector3(-4.2, 0, -3.0), Vector3(4.2, 0, -3.0), Vector3(0, 0, -10.0), Vector3(0, 0, 10.0)]
	super()
	# Aviões não se batem no ar; navios contam como cenário.
	collision_mask = Game.LAYER_SIGHT
	wish_dir = -global_basis.z
	_sound.stream = Sfx.stream("jet")
	_sound.bus = Settings.EFFECTS
	_sound.unit_size = 26.0
	_sound.max_distance = 1200.0
	_sound.volume_db = -60.0
	add_child(_sound)
	_sound.play(randf())


## Já no ar, na direção em que está virado.
func airborne() -> void:
	phase = Phase.FLYING
	landed = false
	speed = CRUISE * pace
	velocity = -global_basis.z * speed
	wish_dir = -global_basis.z
	_power = 0.6
	_body.gear.visible = false


func control(player: Player) -> void:
	throttle = Input.get_axis("move_back", "move_forward")
	slide = Input.get_axis("move_left", "move_right")
	wants_surge = phase == Phase.FLYING and Input.is_action_pressed("sprint")
	wish_dir = Basis.from_euler(Vector3(player.pitch, player.yaw, 0)) * Vector3.FORWARD
	machine_gun = phase == Phase.FLYING and Input.is_action_pressed("fire")
	notice = ""
	match phase:
		Phase.PARKED:
			if can_launch:
				notice = Settings.hint("Segure [{move_forward}] para decolar")
				if throttle > 0.0:
					_launch()
		Phase.FLYING:
			_assist_aim()
			if Input.is_action_just_pressed("aim"):
				if lock >= 1.0 and missiles > 0:
					launch_missile(lock_target)
				else:
					Sfx.play("click", -4.0)
			if Input.is_action_just_pressed("grenade"):
				drop_flares()
			if returning:
				notice = "Fora da área de combate: voltando"
				var home := atan2(global_position.x, global_position.z)
				player.yaw = rotate_toward(player.yaw, home, TURN * 1.3 * get_physics_process_delta_time())
			elif can_land():
				notice = Settings.hint("Segure [{move_back}] para pousar")
				if throttle < 0.0:
					_begin_landing()


func _idle() -> void:
	super()
	throttle = 0.0
	slide = 0.0
	wants_surge = false


func eye() -> Vector3:
	return _cockpit.get_global_transform_interpolated().origin if _cockpit else pivot()


func pivot() -> Vector3:
	return model.get_global_transform_interpolated().origin + Vector3(0, 2.6, 0)


func view_roll() -> float:
	return _bank * 0.4


func view_fov() -> float:
	return -7.0 + clampf((speed - CRUISE) / (FAST - CRUISE), -0.6, 1.0) * 9.0


func show_inside(on: bool) -> void:
	if _cockpit:
		_cockpit.visible = on
		_body.visible = not on


func leave_block() -> String:
	return "" if phase == Phase.PARKED else "Pouse no porta-aviões para sair"


func center() -> Vector3:
	return model.global_position


func fire() -> bool:
	return false


func _physics_process(delta: float) -> void:
	super(delta)
	if not alive:
		return
	_bump_cd = maxf(_bump_cd - delta, 0.0)
	match phase:
		Phase.PARKED:
			speed = 0.0
			velocity = Vector3.ZERO
		Phase.LAUNCH:
			_run_deck(delta)
		Phase.FLYING:
			_fly(delta)
			if team == Team.PLAYER:
				_update_lock(delta)
		Phase.LANDING:
			_glide(delta)
		Phase.ROLL:
			_brake(delta)
	landed = phase == Phase.PARKED
	altitude = maxf(global_position.y - world.top(global_position.x, global_position.z), 0.0)
	if missiles < MISSILES:
		_missile_refill += delta
		if _missile_refill >= MISSILE_RELOAD:
			_missile_refill = 0.0
			missiles += 1
			if not heavy:
				_body.rails[MISSILES - missiles].visible = true
	var power := 0.0
	match phase:
		Phase.PARKED: power = 0.12 if driver else 0.0
		Phase.LAUNCH: power = 1.0
		Phase.FLYING: power = 0.6 + throttle * 0.4
		Phase.LANDING: power = 0.25
	_power = move_toward(_power, power, delta * 1.6)
	_body.burn(_power)
	model.rotation.z = _bank
	# Por dentro, a inclinação é mais suave do que a do avião.
	if _cockpit:
		_cockpit.rotation.z = -_bank * 0.45
	_sound.volume_db = lerpf(-34.0, -5.0 if driver else 2.0, sqrt(_power)) if _power > 0.02 else -60.0
	_sound.pitch_scale = 0.7 + 0.55 * _power


# --- Voo ---------------------------------------------------------------------

func _fly(delta: float) -> void:
	_check_area()
	var wish := wish_dir
	if returning:
		wish = Vector3(-global_position.x, 0, -global_position.z).normalized()
	var pitch_goal := _safe_pitch(clampf(asin(clampf(wish.y, -1.0, 1.0)), -MAX_PITCH, MAX_PITCH))
	var error := Vector2(angle_difference(rotation.y, atan2(-wish.x, -wish.z)), pitch_goal - rotation.x)
	var hard := SURGE if surging else 1.0
	var goal := (error * 3.2).limit_length(turn_speed() * hard)
	_rate = _rate.move_toward(goal, 4.5 * agility * hard * delta)
	rotation.y = wrapf(rotation.y + _rate.x * delta, -PI, PI)
	rotation.x = clampf(rotation.x + _rate.y * delta, -MAX_PITCH, MAX_PITCH)
	_bank = lerpf(_bank, clampf(_rate.x / TURN * 1.15, -1.4, 1.4) - slide * 0.5, 1.0 - exp(-5.0 * delta))

	var fast := lerpf(CRUISE, FAST if throttle > 0.0 else SLOW, absf(throttle)) * pace
	if surging and _rate.length() > 0.5:
		fast = SLOW * pace
		if driver:
			driver.add_shake(delta * 1.9)
	speed = move_toward(speed, fast * lerpf(1.0, power_factor(), 0.45), (38.0 if fast > speed else 46.0) * delta)
	velocity = -global_basis.z * speed + global_basis.x * slide * SLIDE
	var before := velocity
	move_and_slide()
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var impact := -before.dot(hit.get_normal())
		if impact > SAFE_IMPACT and _bump_cd <= 0.0:
			_bump_cd = 0.4
			Sfx.play_at("crack", hit.get_position(), 6.0)
			take_damage((impact - SAFE_IMPACT) * 9.0, hit.get_position())
			# Raspou: o nariz sai para o lado livre.
			var away := before.slide(hit.get_normal()).normalized() + hit.get_normal() * 0.4
			rotation.y = atan2(-away.x, -away.z)


## Curva possível agora: devagar vira mais.
func turn_speed() -> float:
	return TURN * agility * lerpf(1.25, 0.8, inverse_lerp(SLOW, FAST, clampf(speed, SLOW, FAST)))


## Limita o mergulho ao que ainda dá para recuperar antes do mar, dos morros e dos navios.
func _safe_pitch(goal: float) -> float:
	var pace_now := maxf(speed, SLOW)
	var radius := pace_now / (turn_speed() * 0.6)
	# O nariz demora um instante para responder: conta com a altura de daqui a pouco.
	var y := global_position.y + velocity.y * 0.35 - CLEARANCE
	var lowest := -MAX_PITCH
	for i in 11:
		var t := i * 0.3
		var p := global_position + velocity.rotated(Vector3.UP, _rate.x * t * 0.5) * t
		var room := y - world.top(p.x, p.z)
		if room < 0.0:
			lowest = maxf(lowest, minf(-room * 1.4 / (pace_now * maxf(t - 0.7, 0.2)), 1.1))
		else:
			lowest = maxf(lowest, -acos(clampf(1.0 - room / radius, -1.0, 1.0)))
	var above := CEILING - global_position.y
	var steepest := maxf(above * 0.02, -0.4) if above < 0.0 else acos(clampf(1.0 - above / radius, -1.0, 1.0))
	return clampf(goal, lowest, maxf(steepest, lowest))


func _check_area() -> void:
	var out := Vector2(global_position.x, global_position.z).length()
	if team == Team.PLAYER:
		returning = out > world.limit if not returning else out > world.limit - 260.0


# --- Porta-aviões ------------------------------------------------------------

func _launch() -> void:
	phase = Phase.LAUNCH
	Sfx.play_at("whoosh", global_position, 6.0, 500.0)
	if driver:
		driver.add_shake(0.5)


## Catapulta: acelera em linha reta até acabar o convés.
func _run_deck(delta: float) -> void:
	speed += LAUNCH_ACCEL * delta
	velocity = -global_basis.z * speed
	global_position += velocity * delta
	if driver:
		driver.add_shake(delta * 1.9)
	if world.height(global_position.x, global_position.z) < global_position.y - 3.0:
		phase = Phase.FLYING
		_body.gear.visible = false


## Atrás do navio, não muito alto e mais ou menos de frente para o convés.
func can_land() -> bool:
	if runway == null or not runway.alive:
		return false
	var at := global_position - runway.touchdown()
	return at.z > 170.0 and at.z < 950.0 and absf(at.x) < at.z * 0.65 and at.y < at.z * 0.6 + 40.0 and absf(rotation.y) < 1.1


## Daqui em diante, o pouso é automático.
func _begin_landing() -> void:
	phase = Phase.LANDING
	_body.gear.visible = true
	machine_gun = false
	lock_target = null
	lock = 0.0
	var end := runway.touchdown()
	var reach := global_position.distance_to(end) * 0.36
	_path.clear_points()
	_path.add_point(global_position, Vector3.ZERO, -global_basis.z * reach)
	_path.add_point(end, Vector3(0, 0.13, 1).normalized() * reach, Vector3.ZERO)
	_path_at = 0.0


func _glide(delta: float) -> void:
	speed = move_toward(speed, LANDING_SPEED, 24.0 * delta)
	_path_at += speed * delta
	var here := _path.sample_baked(_path_at)
	var ahead := here.direction_to(_path.sample_baked(_path_at + 6.0))
	if _path_at + 6.0 >= _path.get_baked_length():
		ahead = Vector3.FORWARD
	velocity = (here - global_position) / delta
	global_position = here
	var goal := atan2(-ahead.x, -ahead.z)
	var turned := clampf(angle_difference(rotation.y, goal), -1.2 * delta, 1.2 * delta)
	_steer_with_view(turned, move_toward(rotation.x, asin(ahead.y) + 0.05, 0.6 * delta) - rotation.x)
	_bank = lerpf(_bank, clampf(turned / delta, -0.7, 0.7), 1.0 - exp(-4.0 * delta))
	if _path_at >= _path.get_baked_length():
		phase = Phase.ROLL
		Sfx.play_at("impact", global_position, 8.0)
		if driver:
			driver.add_shake(0.6)


## Cabo de parada.
func _brake(delta: float) -> void:
	speed = move_toward(speed, 0.0, 27.0 * delta)
	velocity = Vector3(0, 0, -speed)
	global_position += velocity * delta
	global_position.x = lerpf(global_position.x, runway.touchdown().x, 1.0 - exp(-4.0 * delta))
	_steer_with_view(clampf(angle_difference(rotation.y, 0.0), -1.0 * delta, 1.0 * delta), -rotation.x * minf(5.0 * delta, 1.0))
	_bank = lerpf(_bank, 0.0, 1.0 - exp(-8.0 * delta))
	if speed <= 0.0:
		rotation.x = 0.0
		phase = Phase.PARKED


## Vira o avião levando junto o olhar do piloto.
func _steer_with_view(yaw: float, pitch: float) -> void:
	rotation.y += yaw
	rotation.x += pitch
	if driver:
		driver.yaw = wrapf(driver.yaw + yaw, -PI, PI)
		driver.pitch = move_toward(driver.pitch, 0.0, 0.25 * get_physics_process_delta_time())


# --- Armas -------------------------------------------------------------------

func _assist_aim() -> void:
	var best := GUN_ASSIST
	for a: Armor in get_tree().get_nodes_in_group("armor"):
		if a.team == team or not a is Aircraft:
			continue
		var to := a.center() - gun.global_position
		var angle := wish_dir.angle_to(to)
		if angle < best and to.length() < mg_range:
			best = angle
			aim_point = a.center()


## Trava no inimigo mais perto do centro da tela; trocar de alvo recomeça a contagem.
func _update_lock(delta: float) -> void:
	_lock_think -= delta
	if _lock_think <= 0.0:
		_lock_think = 0.1
		var found := _find_target()
		if found != lock_target:
			lock_target = found
			lock = 0.0
	if lock_target == null or missiles == 0:
		lock = 0.0
		return
	var was := lock
	lock = minf(lock + delta / LOCK_TIME, 1.0)
	if driver and lock >= 1.0 and was < 1.0:
		Sfx.play("done", -8.0, 0.0)


func _find_target() -> Armor:
	var best: Armor = null
	var best_angle := LOCK_CONE
	for a: Armor in get_tree().get_nodes_in_group("armor"):
		if a.team == team:
			continue
		var to := a.center() - center()
		# Quem já está travado tem preferência, para o alvo não ficar pulando.
		var angle := wish_dir.angle_to(to) - (0.05 if a == lock_target else 0.0)
		if angle > best_angle or to.length() > LOCK_RANGE or (-global_basis.z).angle_to(to) > 0.7:
			continue
		var q := PhysicsRayQueryParameters3D.create(center(), a.center(), Game.LAYER_SIGHT, [get_rid(), a.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(q):
			continue
		best = a
		best_angle = angle
	return best


## Repõe todos os mísseis de uma vez, como no treino.
func rearm() -> void:
	missiles = MISSILES
	_missile_refill = 0.0
	for rail in _body.rails:
		rail.visible = true


func launch_missile(prey: Armor) -> Missile:
	if missiles <= 0 or not alive:
		return null
	var rail := _body.rails[(MISSILES - missiles) % _body.rails.size()]
	if not heavy:
		rail.visible = false
	missiles -= 1
	_missile_refill = 0.0
	var m := Missile.fire_at(rail.global_position, -global_basis.z, prey, missile_damage, self)
	m.velocity = velocity - global_basis.z * 30.0
	m.cruise = missile_speed
	m.thrust = 170.0
	m.turn = missile_turn
	m.proximity = 7.0
	m.life = 7.0
	# Voa depressa: precisa de mais fumaça para o rastro não ficar falhado.
	m._trail.amount = 170
	m._trail.lifetime = 1.7
	m._trail.scale_amount_min = 0.5
	m._trail.scale_amount_max = 0.9
	m.landed.connect(func(kills: Array[bool]) -> void:
		if is_instance_valid(self):
			hit_result.emit(kills))
	Sfx.play_at("rocket", rail.global_position, 4.0, 700.0)
	if driver:
		driver.add_shake(0.2)
	return m


# --- Queda -------------------------------------------------------------------

func _destroy() -> void:
	super()
	_spin = signf(_bank) if absf(_bank) > 0.1 else (1.0 if randf() < 0.5 else -1.0)
	show_inside(false)
	_body.burn(0.0)
	if phase != Phase.FLYING:
		_sink()


func _fall(delta: float) -> void:
	_fall_t += delta
	_bank += _spin * 3.2 * delta
	model.rotation.z = _bank
	rotation.x = move_toward(rotation.x, -1.0, 0.55 * delta)
	velocity = -global_basis.z * speed * 0.85 + Vector3(0, -14.0 * _fall_t, 0)
	move_and_slide()
	if get_slide_collision_count() > 0 or global_position.y < 0.0 or _fall_t > 9.0:
		_sink()


## Explode ao bater e some no mar.
func _sink() -> void:
	_falling = false
	set_physics_process(false)
	collision_layer = 0
	_smoke.emitting = false
	_sound.stop()
	model.visible = false
	Fx.root.explosion(center(), 1.5)
	Sfx.play_at("explosion", center(), 10.0, 900.0)
	if global_position.y < 6.0:
		Fx.root.splash(Vector3(global_position.x, 0.5, global_position.z), 1.6)
	if driver == null:
		create_tween().tween_callback(queue_free).set_delay(2.5)


# --- Modelo ------------------------------------------------------------------

func _build() -> void:
	model.position.y = PlaneBody.STANCE
	model.scale = Vector3.ONE * size
	_body = PlaneBody.new(paint, stripe, heavy)
	_body.trail_size = 1.0 if team == Team.PLAYER else 2.2
	model.add_child(_body)
	var dark := Color(0.13, 0.14, 0.15)

	# Canhão no nariz: quase fixo, só corrige um pouco a direção.
	turret.position = Vector3(0, -0.35, -4.4) if not heavy else Vector3(0, -1.0, -8.0)
	muzzle.position = Vector3(0, 0, -3.2)
	_coax.position = muzzle.position
	gun.add_child(_coax)

	if team == Team.PLAYER and not heavy:
		_build_cockpit(dark)
	var hull := BoxShape3D.new()
	hull.size = Vector3(2.6, 2.0, 13.0) if not heavy else Vector3(3.4, 3.4, 20.0)
	hull.size *= size
	Kit.collider(self, hull, Vector3(0, PlaneBody.STANCE, 0))
	var wings := BoxShape3D.new()
	wings.size = Vector3(10.0, 0.7, 4.6) if not heavy else Vector3(21.0, 1.6, 4.6)
	wings.size *= size
	Kit.collider(self, wings, Vector3(0, PlaneBody.STANCE + 0.1, 1.6 * size if not heavy else 0.0))


## Interior visto pelo piloto, com um nariz e asas próprios: a origem é a altura dos olhos.
func _build_cockpit(dark: Color) -> void:
	_cockpit = Node3D.new()
	_cockpit.position = Vector3(0, 1.18, -3.0)
	_cockpit.visible = false
	model.add_child(_cockpit)
	var frame := paint.darkened(0.5)
	Kit.loft(_cockpit, [Kit.hexagon(-2.6, 0.05, 0.04, -0.16), Kit.hexagon(-0.8, 0.3, 0.17), Kit.hexagon(1.7, 0.56, 0.26)],
		Vector3(0, -1.3, -2.9), paint)
	Kit.box(_cockpit, Vector3(0.86, 0.2, 0.2), Vector3(0, -0.88, -0.9), dark)
	Kit.box(_cockpit, Vector3(0.92, 0.04, 0.3), Vector3(0, -0.77, -0.95), frame, Vector3(0.14, 0, 0))
	for i in 3:
		var glow := Color(0.3, 0.8, 0.55) if i != 1 else Color(0.95, 0.65, 0.2)
		Kit.box(_cockpit, Vector3(0.22, 0.13, 0.02), Vector3(-0.26 + i * 0.26, -0.87, -0.79), glow).material_override = Kit.mat(glow.darkened(0.35), 0.7)
	for s: float in [-1.0, 1.0]:
		Kit.box(_cockpit, Vector3(0.035, 1.5, 0.035), Vector3(s * 0.98, 0.0, -0.78), frame, Vector3(0.5, 0, s * 0.42))
		Kit.box(_cockpit, Vector3(0.08, 0.08, 2.6), Vector3(s * 1.0, -0.78, 0.3), frame)
		Kit.slab(_cockpit, PackedVector2Array([Vector2(s * 0.9, 1.6), Vector2(s * 5.2, 5.5), Vector2(s * 5.2, 6.8), Vector2(s * 0.9, 7.0)]),
			0.16, Vector3(0, -1.16, 0), paint)
	Kit.box(_cockpit, Vector3(1.4, 0.04, 0.04), Vector3(0, 0.59, -0.45), frame)
