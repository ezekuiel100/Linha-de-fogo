extends Node
## Robô que joga a missão da planície. Como o bot.gd, não aprova nem reprova: mede a dificuldade.
## Uso: tests/bot.sh 8 0.012 tank_bot

const REACTION := 0.6
const LIMIT := 420.0

## Erro de mira em radianos.
var aim_error := 0.012
var main: Node
var player: Player
var mission: PlainsMission
var tank: Tank
var t := 0.0

var _target: Node3D
var _seen_for := 0.0
var _error := Vector2.ZERO
var _error_t := 0.0
var _path := PackedVector3Array()
var _path_i := 0
var _repath := 0.0
var _retreat := false
var _reverse := 0.0
var _stuck := 0.0
var _before := 1000.0
## Dano recebido por tipo de atacante e pelo lado atingido.
var _by_source := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--erro="):
			aim_error = float(arg.trim_prefix("--erro="))
	Game.mission = 1
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.ready_to_play:
		await get_tree().process_frame
	player = main.player
	mission = main.mission
	tank = mission.player_tank
	player.enter(tank)
	tank.damaged.connect(_on_damaged)
	var last := tank.health
	var damage := 0.0
	var marks := {}
	while t < LIMIT and player.alive and not main.finished:
		await get_tree().physics_frame
		var delta := get_physics_process_delta_time()
		t += delta
		damage += maxf(last - tank.health, 0.0)
		_before = tank.health
		last = tank.health
		if player.alive:
			_play(delta)
		var step: String = PlainsMission.Step.keys()[mission.step]
		if not marks.has(step):
			marks[step] = int(t)
	var result := "VENCEU" if main.finished and player.alive else ("MORREU" if not player.alive else "TEMPO")
	print("BOT %s em %d s | etapa %s | soldados %d | blindados %d | dano %d %s | %s" % [result, t,
		PlainsMission.Step.keys()[mission.step], main._kills, main._wrecks, damage, _by_source, marks])
	if result == "TEMPO":
		print("BOT   parado em %s | vida %d | recuando %s | alvo %s | velocidade %.1f" % [
			tank.global_position.round(), tank.health, _retreat, _target, tank.speed])
		for e in mission.tanks:
			print("BOT   blindado em %s | velocidade %.1f | a %.0f m" % [
				e.global_position.round(), e.speed, _flat(e).length()])
	get_tree().quit()


func _on_damaged(from: Vector3) -> void:
	var source := "perto"
	var best := 6.0
	for a: Node3D in get_tree().get_nodes_in_group("armor") + main.enemies:
		var d := a.global_position.distance_to(from)
		if a != tank and d < best:
			best = d
			source = "canhão" if a is AtGun else ("blindado" if a is Tank else "foguete")
	var to := tank.global_basis.inverse() * (from - tank.global_position)
	source += " frente" if absf(atan2(to.x, -to.z)) < 0.9 else " lado/trás"
	_by_source[source] = _by_source.get(source, 0) + int(_before - tank.health)
	_before = tank.health


func _play(delta: float) -> void:
	_pick_target(delta)
	if tank.health < 380.0:
		_retreat = true
	elif tank.health > 850.0:
		_retreat = false

	var heavy := _target is Armor
	if _target:
		_aim(delta)
	else:
		player.pitch = rotate_toward(player.pitch, 0.0, delta)
	var ready := _target != null and _seen_for > REACTION
	# Perfurante contra blindados; explosiva contra canhões e o posto.
	_hold("weapon_2", _target is Tank and tank.load_type == 0)
	_hold("weapon_1", heavy and not _target is Tank and tank.load_type == 1)
	_hold("grenade", _retreat and heavy and tank.smoke_left <= 0.0)
	_hold("fire", ready and heavy and tank.reload_left <= 0.0 and tank.on_target(0.02))
	_hold("machine_gun", ready and not heavy and not tank.overheated)

	if _reverse > 0.0:
		_reverse -= delta
		_steer(-1.0, 0.4)
	elif _retreat and heavy:
		_steer(-1.0, 0.0)
	elif _retreat or (heavy and _flat(_target).length() < 95.0):
		# Parado, vira a frente do casco para a ameaça.
		var to := _flat(_target) if _target else Vector2.ZERO
		var turn := angle_difference(tank.rotation.y, atan2(-to.x, -to.y)) if _target else 0.0
		_steer(0.0, clampf(turn * 3.0, -1.0, 1.0))
	else:
		_advance(delta)


func _goal() -> Vector3:
	var best := mission.bunker.global_position + Vector3(0, 0, 22)
	var list: Array = mission.guns if not mission.guns.is_empty() else mission.tanks
	var best_dist := INF
	for a: Armor in list:
		var d := a.global_position.distance_to(tank.global_position)
		if d < best_dist:
			best_dist = d
			best = a.global_position
	return best


func _advance(delta: float) -> void:
	_repath -= delta
	if _repath <= 0.0:
		_repath = 2.0
		_path = main.world.tank_path(tank.global_position, _goal())
		_path_i = 0
	while _path_i < _path.size() and Vector2(_path[_path_i].x - tank.global_position.x,
			_path[_path_i].z - tank.global_position.z).length() < 3.0:
		_path_i += 1
	if _path_i >= _path.size():
		_steer(0.0, 0.0)
		return
	var to := _path[_path_i] - tank.global_position
	var turn := angle_difference(tank.rotation.y, atan2(-to.x, -to.z))
	_steer(1.0 if absf(turn) < 0.7 else 0.0, clampf(turn * 3.0, -1.0, 1.0))
	if _target == null:
		player.yaw = rotate_toward(player.yaw, atan2(-to.x, -to.z), 1.5 * delta)
	_stuck = _stuck + delta if absf(turn) < 0.7 and absf(tank.speed) < 0.5 else 0.0
	if _stuck > 1.5:
		_stuck = 0.0
		_reverse = 1.5


func _pick_target(delta: float) -> void:
	var best: Node3D = null
	var best_score := INF
	for a: Armor in get_tree().get_nodes_in_group("armor"):
		var d := _flat(a).length()
		if a.team == Armor.Team.ENEMY and d < 140.0 and d < best_score and _visible(a.center()):
			best = a
			best_score = d
	for e: Enemy in main.enemies:
		# Lança-foguete é prioridade; soldado comum só quando não há blindado.
		var d := _flat(e).length() + (0.0 if e.kind == Enemy.Kind.ROCKET else 90.0)
		if d < 100.0 and d < best_score and _visible(e.global_position + Vector3(0, 1.3, 0)):
			best = e
			best_score = d
	if best != _target:
		_target = best
		_seen_for = 0.0
	_seen_for += delta


func _aim(delta: float) -> void:
	_error_t -= delta
	if _error_t <= 0.0:
		_error_t = 0.6
		_error = Vector2(randfn(0, aim_error), randfn(0, aim_error))
	var at: Vector3 = _target.center() if _target is Armor else _target.global_position + Vector3(0, 1.1, 0)
	if _target is Tank:
		at += _target.velocity * at.distance_to(tank.global_position) / tank.shell_speed
	var to := at - player.camera.global_position
	player.yaw = rotate_toward(player.yaw, atan2(-to.x, -to.z) + _error.x, 3.5 * delta)
	player.pitch = rotate_toward(player.pitch, atan2(to.y, Vector2(to.x, to.z).length()) + _error.y, 2.5 * delta)


## Conta a visão do cano, e não a da escotilha: é dele que o tiro sai.
func _visible(at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(tank.gun.global_position, at, Game.LAYER_WORLD)
	return tank.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _flat(n: Node3D) -> Vector2:
	return Vector2(n.global_position.x - tank.global_position.x, n.global_position.z - tank.global_position.z)


## O robô pensa em relação ao casco; as teclas valem pela visão, com o lado fixo enquanto apertadas.
func _steer(forward: float, left: float) -> void:
	var side := tank._side
	if signf(forward * side) != tank._pressed:
		side = tank.view_side(player)
		if signf(forward * side) == tank._pressed:
			# Solta por um quadro, para o tanque escolher o lado de novo.
			side = 0.0
	forward *= side
	Input.action_press("move_forward", maxf(forward, 0.0))
	Input.action_press("move_back", maxf(-forward, 0.0))
	Input.action_press("move_left", maxf(left, 0.0))
	Input.action_press("move_right", maxf(-left, 0.0))


func _hold(action: String, on: bool) -> void:
	if on != Input.is_action_pressed(action):
		if on:
			Input.action_press(action)
		else:
			Input.action_release(action)
