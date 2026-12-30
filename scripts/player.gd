class_name Player
extends CharacterBody3D
## Jogador em primeira pessoa: movimento, câmera, vida, interação e direção dos veículos.

signal damaged(from: Vector3)
signal died

const WALK := 4.6
const SPRINT := 7.2
const CROUCH := 2.4
const AIM_WALK := 2.8
const JUMP := 4.6
const GRAVITY := 13.0
const BODY_MASK := Game.LAYER_WORLD | Game.LAYER_ENEMY | Game.LAYER_LIMIT | Game.LAYER_VEHICLE
const STAND_H := 1.8
const CROUCH_H := 1.15
const MOUSE_SCALE := 0.0021
const MAX_HEALTH := 100.0
const REGEN_DELAY := 5.0
const HIT_GAP := 0.2
const REGEN_RATE := 14.0
const FOV_SIGHT := 20.0
const PASS_RADIUS := 3.2
const PASS_INTERVAL := 0.16

var health := MAX_HEALTH
var alive := true
var yaw := 0.0
var pitch := 0.0
var recoil := Vector2.ZERO
## Pressão acumulada da rajada e impulso curto do lado por onde a bala passou.
var suppression := 0.0
var pass_direction := Vector2.ZERO
var crouching := false
var sprinting := false
var prompt := ""
## Quanto já segurou a tecla de uso, de 0 a 1.
var use_progress := 0.0
## Na base ninguém se machuca, nem com a própria granada.
var safe := false
var interactables: Array[Interactable] = []
## Preenchido a bordo do helicóptero: a câmera acompanha este ponto.
var seat: Node3D
var _before_flight: Vector3
var _before_yaw: float
var _trigger_held := false
## Veículo que está dirigindo.
var vehicle: Vehicle
var third_person := false

var camera: Camera3D
var weapon: Weapon

var _capsule := CapsuleShape3D.new()
var _shape: CollisionShape3D
var _rig: Node3D
var _eye := 1.62
var _since_hit := 99.0
var _step_dist := 0.0
var _fall_speed := 0.0
var _dip := 0.0
var _shake := 0.0
var _flyby := AudioStreamPlayer3D.new()
var _flyby_velocity := Vector3.ZERO
var _pass_cd := 0.0
var _pulse := AudioStreamPlayer.new()
var _using: Interactable
var _use_spent := false
var _sight := 0.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = Game.LAYER_PLAYER
	collision_mask = BODY_MASK
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	_capsule.radius = 0.35
	_capsule.height = STAND_H
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = STAND_H / 2.0
	add_child(_shape)

	# A câmera segue o corpo a cada quadro, sem o atraso da interpolação da física.
	_rig = Node3D.new()
	_rig.top_level = true
	_rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_rig)
	camera = Camera3D.new()
	camera.near = 0.04
	camera.far = 500.0
	camera.fov = Settings.fov
	_rig.add_child(camera)
	camera.make_current()
	# Dois canais da própria missão. Seguem a pausa e somem com o jogador.
	_flyby.stream = Sfx.stream("flyby")
	_flyby.bus = Settings.EFFECTS
	_flyby.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_rig.add_child(_flyby)
	_pulse.stream = Sfx.stream("pulse")
	_pulse.bus = Settings.EFFECTS
	_rig.add_child(_pulse)
	weapon = Weapon.new()
	weapon.player = self
	camera.add_child(weapon)
	# No menu de opções o jogo está parado, e a mudança precisa aparecer assim mesmo.
	Settings.video_changed.connect(_update_fov)


func _unhandled_input(event: InputEvent) -> void:
	if alive and camera.is_current() and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := MOUSE_SCALE * Game.sensitivity * (camera.fov / Settings.fov)
		# Com a câmera inclinada numa curva, o mouse continua valendo pelo que se vê na tela.
		var moved: Vector2 = event.screen_relative.rotated(-camera.rotation.z)
		yaw = wrapf(yaw - moved.x * k, -PI, PI)
		pitch = clampf(pitch - moved.y * k, -1.5, 1.5)


func _process(delta: float) -> void:
	recoil = recoil.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta))
	_dip = lerpf(_dip, 0.0, 1.0 - exp(-9.0 * delta))
	var eye_goal := 0.35 if not alive else (1.0 if crouching else 1.62)
	_eye = lerpf(_eye, eye_goal, 1.0 - exp(-(5.0 if not alive else 12.0) * delta))
	if seat:
		# Ao olhar para baixo ou para os lados, incline-se para fora da porta
		# para a linha de tiro não cruzar o piso ou as colunas da cabine.
		var facing := seat.global_rotation.y
		var turn := clampf(angle_difference(facing, yaw), -1.28, 1.28)
		yaw = facing + turn
		pitch = clampf(pitch, -1.3, 0.32)
		var lean_out := maxf(smoothstep(0.24, 0.96, absf(turn)), smoothstep(0.32, 1.02, -pitch))
		_rig.global_position = seat.to_global(Vector3.FORWARD * 0.94 * lean_out)
	elif vehicle:
		_rig.global_position = _vehicle_eye(delta)
	else:
		_rig.global_position = get_global_transform_interpolated().origin + Vector3(0, _eye - _dip, 0)
	_shake = maxf(_shake - delta * 1.7, 0.0)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * _shake * 0.05
	var lean := vehicle.view_roll() if vehicle else (0.0 if alive else 0.9)
	_update_suppression(delta)
	# Inclinação em torno da linha de mira, sem mexer em pitch, yaw ou dispersão.
	lean += pass_direction.x * 0.035
	var roll := lerpf(camera.rotation.z, lean, 1.0 - exp(-4.0 * delta))
	camera.rotation = Vector3(clampf(pitch + recoil.y, -1.55, 1.55), yaw + recoil.x, roll) + jolt
	_update_fov()


func _update_fov() -> void:
	if vehicle:
		camera.fov = lerpf(Settings.fov, FOV_SIGHT, smoothstep(0.0, 1.0, _sight)) + vehicle.view_fov()
		return
	# Sem luneta, a mira aproxima sempre na mesma proporção do campo de visão escolhido.
	var aimed := weapon.gun.aim_fov * (1.0 if weapon.gun.scoped else Settings.fov / Settings.FOV_DEFAULT)
	camera.fov = lerpf(Settings.fov, aimed, weapon.aim_amount) + (4.0 if sprinting else 0.0)


func _physics_process(delta: float) -> void:
	if seat:
		global_position = seat.global_position - Vector3(0, 1.62, 0)
		return
	if vehicle:
		global_position = vehicle.global_position
		if alive:
			_drive()
		return
	_since_hit += delta
	if alive and _since_hit > regen_delay():
		health = minf(health + REGEN_RATE * delta, MAX_HEALTH)

	var input := Vector2.ZERO
	if alive:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		_update_crouch()
		_update_interact(delta)
		if seat:
			return
	sprinting = alive and Input.is_action_pressed("sprint") and input.y < -0.3 \
		and not crouching and not weapon.busy_aiming()

	var speed := WALK
	if crouching:
		speed = CROUCH
	elif sprinting:
		speed = SPRINT
	elif weapon.aim_amount > 0.5:
		speed = AIM_WALK
	speed *= weapon.gun.pace

	var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	var goal := dir * speed
	var accel := 45.0 if is_on_floor() else 9.0
	velocity.x = move_toward(velocity.x, goal.x, accel * delta)
	velocity.z = move_toward(velocity.z, goal.z, accel * delta)

	if is_on_floor():
		if _fall_speed < -5.0:
			_dip = minf(-_fall_speed * 0.03, 0.4)
			Sfx.play("step", 2.0)
		if alive and not crouching and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
	_fall_speed = velocity.y
	move_and_slide()
	_footsteps(delta)


func _exposed() -> bool:
	return alive and not safe and not seat and not vehicle and camera.is_current()


## Projeta os ouvidos no segmento que termina no primeiro obstáculo. Uma bala
## que para antes de passar pelo jogador não produz o assobio de passagem.
func bullet_pass(from: Vector3, to: Vector3) -> void:
	if not _exposed():
		return
	var ear := camera.global_position
	var path := to - from
	var along := (ear - from).dot(path)
	if along < 0.0 or along >= path.length_squared():
		return
	var offset := from + path * (along / path.length_squared()) - ear
	var distance := offset.length()
	if distance >= PASS_RADIUS:
		return
	# Uma parede paralela ao tiro também protege quem está do outro lado.
	var q := PhysicsRayQueryParameters3D.create(ear, ear + offset, Game.LAYER_SIGHT | Game.LAYER_VEHICLE)
	if get_world_3d().direct_space_state.intersect_ray(q):
		return
	var strength := 1.0 - smoothstep(0.35, PASS_RADIUS, distance)
	if strength <= 0:
		return
	suppression = minf(1.0, suppression + strength * 0.55)
	var local := camera.global_basis.inverse() * offset.normalized()
	pass_direction = Vector2(local.x, -local.y) * strength
	if _pass_cd > 0:
		return
	_pass_cd = PASS_INTERVAL
	_flyby_velocity = path.normalized() * 22.0
	_flyby.position = offset - _flyby_velocity * Sfx.FLYBY_PEAK
	_flyby.volume_db = linear_to_db(strength * 0.94)
	_flyby.pitch_scale = randf_range(0.88, 1.14)
	_flyby.play()


func _update_suppression(delta: float) -> void:
	if suppression <= 0.0 and _pass_cd <= 0.0 and not _pulse.playing and not _flyby.playing:
		return
	if not _exposed():
		suppression = 0.0
		pass_direction = Vector2.ZERO
		_pass_cd = 0.0
		_pulse.stop()
		_flyby.stop()
		return
	_pass_cd = maxf(_pass_cd - delta, 0.0)
	_flyby.position += _flyby_velocity * delta
	pass_direction = pass_direction.move_toward(Vector2.ZERO, 4.0 * delta)
	suppression = maxf(suppression - delta * 0.85, 0.0)
	if suppression > 0.55 and not _pulse.playing:
		_pulse.volume_db = lerpf(-16, -6, suppression)
		_pulse.play()


func take_damage(amount: float, from: Vector3, blast := false) -> void:
	# Dentro de um veículo, quem leva o dano é ele, que só repassa o fatal.
	if not alive or safe or seat or (vehicle and vehicle.alive):
		return
	# O intervalo mínimo impede que várias balas juntas matem num instante.
	if _since_hit < HIT_GAP and not blast:
		return
	_since_hit = 0.0
	health -= amount * Game.level().hurt * (0.8 if Progress.has_gear("colete") else 1.0)
	recoil += Vector2(randf_range(-0.012, 0.012), 0.014)
	Sfx.play("hurt", -3.0)
	damaged.emit(from)
	if health <= 0.0:
		health = 0.0
		alive = false
		sprinting = false
		weapon.stow()
		died.emit()


## Espera sem levar tiro até a vida começar a voltar.
func regen_delay() -> float:
	return REGEN_DELAY * Game.level().regen * (0.6 if Progress.has_gear("socorros") else 1.0)


func add_shake(amount: float) -> void:
	_shake = clampf(_shake + amount, 0.0, 1.0)


## Assume o veículo.
func enter(v: Vehicle) -> void:
	# Ao começar já ao volante, espere soltar a tecla usada no embarque.
	_use_spent = Input.is_action_pressed("interact")
	vehicle = v
	v.driver = self
	v.boarded(self)
	v.entry.enabled = false
	v.hit_result.connect(_on_vehicle_hit)
	v.damaged.connect(_on_vehicle_damaged)
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	sprinting = false
	prompt = ""
	use_progress = 0.0
	weapon.stow()
	yaw = v.global_rotation.y
	pitch = 0.0
	Sfx.play("swap")


## Sai pelo primeiro lado que estiver livre.
func leave() -> void:
	var v := vehicle
	var world := v.world
	if v.leave_block() != "":
		prompt = v.leave_block()
		return
	for offset in v.exits:
		var at := v.exit_transform() * offset
		at.y = world.height(at.x, at.z) + 0.25
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = _capsule
		q.transform = Transform3D(Basis(), at + Vector3(0, STAND_H / 2.0, 0))
		q.collision_mask = Game.LAYER_SOLID | Game.LAYER_VEHICLE
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			continue
		step_out(at)
		return
	prompt = "Sem espaço para sair"


## Deixa o veículo e aparece em `at`, sem conferir se ele está parado ou se há espaço.
func step_out(at: Vector3) -> void:
	var v := vehicle
	vehicle = null
	v.driver = null
	v.disembarked()
	v.entry.enabled = true
	v.show_inside(false)
	v.hit_result.disconnect(_on_vehicle_hit)
	v.damaged.disconnect(_on_vehicle_damaged)
	global_position = at
	collision_layer = Game.LAYER_PLAYER
	collision_mask = BODY_MASK
	_sight = 0.0
	weapon.draw()
	reset_physics_interpolation()
	Sfx.play("swap")


## De onde os inimigos tentam enxergar a cabeça do jogador.
func eyes() -> Vector3:
	if vehicle:
		return vehicle.turret.global_position + Vector3(0, 0.7, 0)
	return camera.global_position


## A bordo, o assento controla o movimento e a câmera ativa controla a arma.
func board(target: Node3D) -> void:
	_before_flight = global_position
	_before_yaw = yaw
	seat = target
	_trigger_held = weapon.busy_aiming()
	yaw = seat.global_rotation.y
	pitch = -0.25
	recoil = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	sprinting = false
	crouching = false
	prompt = ""
	use_progress = 0.0
	weapon.holstered = true


func at_door() -> bool:
	return seat != null and not weapon.holstered


## Também acompanha o gatilho durante o mapa e na porta. Assim é possível
## voltar à câmera externa sem soltar o botão no meio de uma rajada.
func door_requested() -> bool:
	var held := weapon.busy_aiming()
	var pressed := held and not _trigger_held
	_trigger_held = held
	return pressed


func door_view(on: bool) -> void:
	weapon.holstered = not on
	if on:
		camera.make_current()


## A posição de desembarque já foi escolhida pelo mapa antes da aproximação.
func disembark() -> void:
	seat = null
	global_position = _before_flight
	reset_physics_interpolation()
	collision_layer = Game.LAYER_PLAYER
	collision_mask = BODY_MASK
	yaw = _before_yaw
	pitch = 0.0
	recoil = Vector2.ZERO
	weapon.holstered = Game.at_base()
	weapon.wait_for_release()


func chest() -> Vector3:
	if vehicle:
		return vehicle.center()
	return global_position + Vector3(0, 0.75 if crouching else 1.2, 0)


func _drive() -> void:
	vehicle.aim_point = _look_point()
	vehicle.control(self)
	if Input.is_action_just_pressed("camera"):
		third_person = not third_person
	if not Input.is_action_pressed("interact"):
		_use_spent = false
		prompt = vehicle.notice
	elif not _use_spent:
		_use_spent = true
		leave()


## Ponto do cenário no centro da tela.
func _look_point() -> Vector3:
	var q := aim_ray()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else q.to


func aim_ray() -> PhysicsRayQueryParameters3D:
	var dir := -camera.global_basis.z
	var from := camera.global_position
	var exclude: Array[RID] = []
	if vehicle:
		# Na câmera externa, ignora o que está entre ela e o veículo.
		from += dir * from.distance_to(vehicle.turret.global_position)
		exclude.append(vehicle.get_rid())
	return PhysicsRayQueryParameters3D.create(from, from + dir * (vehicle.look_range if vehicle else 200.0),
		Game.LAYER_SIGHT | Game.LAYER_VEHICLE | Game.LAYER_ENEMY, exclude)


## Primeira pessoa por padrão; a câmera externa recua até onde o cenário deixar.
func _vehicle_eye(delta: float) -> Vector3:
	_sight = move_toward(_sight, 1.0 if alive and vehicle.has_sight and Input.is_action_pressed("aim") else 0.0, delta * 5.0)
	var inside := alive and (not third_person or _sight > 0.0)
	vehicle.show_inside(inside)
	if inside:
		return vehicle.eye()
	var pivot := vehicle.pivot()
	var want := pivot + Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, 0.8, vehicle.chase)
	var hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(pivot, want, Game.LAYER_WORLD))
	return hit.position.lerp(pivot, 0.08) if hit else want


func _on_vehicle_hit(kills: Array[bool]) -> void:
	for killed in kills:
		Sfx.play("kill" if killed else "hit", -8.0, 0.0)
		weapon.hit_enemy.emit(killed, false)


func _on_vehicle_damaged(from: Vector3) -> void:
	add_shake(clampf(vehicle.last_damage / 180.0, 0.12, 0.5))
	Sfx.play("impact", 2.0)
	damaged.emit(from)


func _update_crouch() -> void:
	var want := Input.is_action_pressed("crouch")
	if want == crouching:
		return
	# Só levanta se houver espaço acima da cabeça.
	if not want and test_move(global_transform, Vector3.UP * (STAND_H - CROUCH_H)):
		return
	crouching = want
	_capsule.height = CROUCH_H if want else STAND_H
	_shape.position.y = _capsule.height / 2.0


func _update_interact(delta: float) -> void:
	var target := _nearest_interactable()
	if target != _using:
		_using = target
		use_progress = 0.0
	prompt = ""
	var pressed := Input.is_action_pressed("interact")
	if not pressed:
		_use_spent = false
	if target == null:
		return
	var reason := target.reason()
	if reason != "":
		prompt = reason
		use_progress = 0.0
		return
	prompt = target.label()
	# Depois de usar algo, é preciso soltar a tecla antes do próximo uso.
	if not pressed or _use_spent:
		var tapped := not pressed and use_progress > 0.0 and target.tap_action != ""
		use_progress = 0.0
		if tapped:
			target.tapped.emit()
		return
	use_progress = 1.0 if target.hold <= 0.0 else use_progress + delta / target.hold
	if use_progress >= 1.0:
		use_progress = 0.0
		_use_spent = true
		target.used.emit()


func _nearest_interactable() -> Interactable:
	var best: Interactable = null
	var best_dist := INF
	for it in interactables:
		var to := it.pos - global_position
		var dist := Vector2(to.x, to.z).length()
		if not it.enabled or dist > it.radius or absf(to.y) > 3.0 or dist >= best_dist:
			continue
		if it.needs_sight:
			var eye := global_position + Vector3(0, _eye, 0)
			var q := PhysicsRayQueryParameters3D.create(eye, it.pos, Game.LAYER_WORLD)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if hit and hit.position.distance_to(it.pos) > 0.8:
				continue
		best = it
		best_dist = dist
	return best


func _footsteps(delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or flat < 0.6:
		return
	_step_dist += flat * delta
	if _step_dist > (2.6 if sprinting else 2.0):
		_step_dist = 0.0
		Sfx.play("step", -14.0 if crouching else -6.0, 0.12)
		if sprinting:
			get_tree().call_group("enemies", "hear", global_position, 11.0)
