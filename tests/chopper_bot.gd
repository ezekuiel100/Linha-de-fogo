extends Node
## Robô que joga a missão da selva. Como o bot.gd, não aprova nem reprova: mede a dificuldade.
## Uso: tests/bot.sh 8 0.015 chopper_bot

const LIMIT := 420.0
## Altura de cruzeiro: acima das copas.
const CRUISE := 27.0

## Erro de mira em radianos; o tempo de reação aos mísseis cresce junto.
var aim_error := 0.015
var main: Node
var player: Player
var mission: JungleMission
var chopper: Chopper
var t := 0.0

var _error := Vector2.ZERO
var _error_t := 0.0
var _alarm_t := 0.0
var _side := 1.0
var _side_t := 0.0
var _target: Node3D
var _seen_for := 0.0
var _before := 0.0
var _by_source := {}
var _missiles := {}
var _retreat := false
var _retreats := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--erro="):
			aim_error = float(arg.trim_prefix("--erro="))
	Game.mission = 2
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.ready_to_play:
		await get_tree().process_frame
	player = main.player
	mission = main.mission
	chopper = mission.chopper
	player.enter(chopper)
	_before = chopper.health
	chopper.damaged.connect(_on_damaged)
	var marks := {}
	var lowest := chopper.health
	while t < LIMIT and player.alive and not main.finished:
		await get_tree().physics_frame
		var delta := get_physics_process_delta_time()
		t += delta
		_before = chopper.health
		lowest = minf(lowest, chopper.health)
		for m in get_tree().get_nodes_in_group("missiles"):
			_missiles[m.get_instance_id()] = true
		if player.alive:
			_play(delta)
		var step: String = JungleMission.Step.keys()[mission.step]
		if not marks.has(step):
			marks[step] = int(t)
	var result := "VENCEU" if main.finished and player.alive else ("MORREU" if not player.alive else "TEMPO")
	print("BOT %s em %d s | etapa %s | soldados %d | defesas %d | vida mínima %d | recuos %d | mísseis %d | dano %s | %s" % [result, t,
		JungleMission.Step.keys()[mission.step], main._kills, main._wrecks, lowest, _retreats, _missiles.size(), _by_source, marks])
	if result == "TEMPO":
		print("BOT   em %s | altitude %.0f | alvo %s | a bordo %d" % [chopper.global_position.round(), chopper.altitude, _target, mission.aboard])
	# O áudio continua em tempo real mesmo com o voo acelerado.
	main.queue_free()
	await get_tree().process_frame
	for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for sound in get_tree().root.find_children("*", kind, true, false):
			sound.stop()
	for i in 6:
		OS.delay_msec(20)
		await get_tree().process_frame
	get_tree().quit()


func _on_damaged(from: Vector3) -> void:
	var source := "batida ou longe"
	var best := 9.0
	for a: Node3D in get_tree().get_nodes_in_group("armor") + main.enemies:
		var d := a.global_position.distance_to(from)
		if a != chopper and d < best:
			best = d
			source = "antiaéreo" if a is Flak else ("míssil" if a is Sam else ("helicóptero" if a is Chopper else ("foguete" if a is Enemy and a.kind == Enemy.Kind.ROCKET else "fuzil")))
	_by_source[source] = _by_source.get(source, 0) + int(_before - chopper.health)
	_before = chopper.health


func _play(delta: float) -> void:
	_side_t -= delta
	if _side_t <= 0.0:
		_side_t = randf_range(1.5, 3.5)
		_side = -_side
	# Iscas, com atraso de reação.
	_alarm_t = _alarm_t + delta if chopper.threat == Aircraft.Threat.MISSILE else 0.0
	_hold("grenade", _alarm_t > 0.7 + aim_error * 20.0 and chopper.flares_left <= 0.0)

	_hold("sprint", _alarm_t > 0.7 + aim_error * 20.0 or _retreat)
	_pick_target(delta)
	if chopper.health < 330.0 and not _retreat and mission.step == JungleMission.Step.RADARS:
		_retreat = true
		_retreats += 1
	elif chopper.health > 720.0:
		_retreat = false
	if _retreat:
		# Volta para perto da base e espera o reparo.
		_hold("fire", false)
		_hold("aim", false)
		var home := mission.pad() - chopper.global_position
		_look_at(mission.pad() + Vector3(0, 10, 0), delta, null)
		_fly(Vector3(home.x, 0, home.z) * 0.03)
		return
	match mission.step:
		JungleMission.Step.RADARS:
			_attack(delta, mission.radars)
		JungleMission.Step.PICKUP:
			_land_at(mission.pickup(), delta)
		JungleMission.Step.RETURN:
			if mission.interceptor and mission.interceptor.alive and _far(mission.interceptor.global_position) < 170.0:
				_attack(delta, [mission.interceptor])
			else:
				_land_at(mission.pad(), delta)
		_:
			_fly(Vector3.ZERO)


## Ataca em zigue-zague, mantendo distância do alvo mais próximo.
func _attack(delta: float, list: Array) -> void:
	var goal: Node3D = list[0]
	for a: Node3D in list:
		if _far(a.global_position) < _far(goal.global_position):
			goal = a
	var aim: Node3D = _target if _target else goal
	_look_at(aim.center() if aim is Armor else aim.global_position + Vector3(0, 1.1, 0), delta, aim)
	var dist := _far(goal.global_position)
	var to := goal.global_position - chopper.global_position
	var ahead := Vector3(to.x, 0, to.z).normalized()
	var wish := ahead * clampf((dist - 85.0) / 20.0, -1.0, 1.0)
	if dist < 130.0:
		wish += ahead.cross(Vector3.UP) * _side * 0.8
	_fly(wish)
	var ready := _target != null and _seen_for > 0.5
	_hold("fire", ready and not chopper.overheated)
	_hold("aim", ready and _target is Armor)


func _land_at(spot: Vector3, delta: float) -> void:
	_hold("fire", _target != null and _seen_for > 0.5)
	_hold("aim", false)
	var to := spot - chopper.global_position
	var flat := Vector3(to.x, 0, to.z)
	if _target:
		_look_at(_target.center() if _target is Armor else _target.global_position + Vector3(0, 1.1, 0), delta, _target)
	else:
		_look_at(spot, delta, null)
	if chopper.landed and flat.length() < 13.0:
		_fly(Vector3.ZERO, -1.0)
	elif flat.length() < 6.0 or (flat.length() < 12.0 and chopper.altitude < 15.0):
		_fly(flat * 0.05, -1.0)
	else:
		# Freia a tempo de parar em cima.
		_fly(flat.normalized() * clampf(flat.length() / 45.0, 0.12, 1.0))


## `wish` é a direção no mundo, de tamanho até 1; sem `climb`, mantém a altura de cruzeiro.
func _fly(wish: Vector3, climb := INF) -> void:
	var local := Basis(Vector3.UP, chopper.rotation.y).inverse() * wish.limit_length(1.0)
	if climb == INF:
		var here := main.world.height(chopper.global_position.x, chopper.global_position.z) as float
		var next := chopper.global_position + chopper.velocity
		var top := maxf(here, main.world.height(next.x, next.z))
		climb = clampf((top + CRUISE - chopper.global_position.y) / 4.0, -1.0, 1.0)
		# Sobe em cima da clareira antes de avançar.
		if chopper.altitude < 14.0 and minf(_far(mission.pad()), _far(mission.pickup())) < 20.0:
			local = Vector3.ZERO
	_axis("move_right", "move_left", local.x)
	_axis("move_back", "move_forward", local.z)
	_axis("jump", "crouch", climb)


func _pick_target(delta: float) -> void:
	var best: Node3D = null
	var best_score := INF
	for a: Armor in get_tree().get_nodes_in_group("armor"):
		if a.team != Armor.Team.ENEMY or _far(a.global_position) > 145.0 or not _visible(a.center(), a):
			continue
		# Radar primeiro: sem ele não há mísseis.
		var d := _far(a.global_position) + (0.0 if a is Radar else 40.0)
		if d < best_score:
			best = a
			best_score = d
	for e: Enemy in main.enemies:
		var d := _far(e.global_position) + (30.0 if e.kind == Enemy.Kind.ROCKET else 70.0)
		if d < 150.0 and d < best_score and _visible(e.global_position + Vector3(0, 1.3, 0), null):
			best = e
			best_score = d
	if best != _target:
		_target = best
		_seen_for = 0.0
	_seen_for += delta


func _look_at(at: Vector3, delta: float, target: Node3D) -> void:
	_error_t -= delta
	if _error_t <= 0.0:
		_error_t = 0.6
		_error = Vector2(randfn(0, aim_error), randfn(0, aim_error))
	if target is Chopper:
		at += target.velocity * at.distance_to(chopper.global_position) / 200.0
	var to := at - player.camera.global_position
	player.yaw = rotate_toward(player.yaw, atan2(-to.x, -to.z) + _error.x, 3.0 * delta)
	player.pitch = rotate_toward(player.pitch, atan2(to.y, Vector2(to.x, to.z).length()) + _error.y, 2.0 * delta)


func _visible(at: Vector3, target: Armor) -> bool:
	var q := PhysicsRayQueryParameters3D.create(player.camera.global_position, at, Game.LAYER_SIGHT)
	if target:
		q.exclude = [target.get_rid()]
	return chopper.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _far(at: Vector3) -> float:
	return Vector2(at.x - chopper.global_position.x, at.z - chopper.global_position.z).length()


func _axis(plus: String, minus: String, value: float) -> void:
	Input.action_press(plus, maxf(value, 0.0))
	Input.action_press(minus, maxf(-value, 0.0))


func _hold(action: String, on: bool) -> void:
	if on != Input.is_action_pressed(action):
		if on:
			Input.action_press(action)
		else:
			Input.action_release(action)
