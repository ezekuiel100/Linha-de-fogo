extends Node
## Robô que joga a missão inteira, com reação e pontaria parecidas com as de uma pessoa.
## Não aprova nem reprova: serve para comparar a dificuldade antes e depois de um ajuste.
## Uso: tests/bot.sh (várias partidas ao mesmo tempo).

const REACTION := 0.45
const LIMIT := 420.0

## Erro de mira em radianos; quanto maior, pior o jogador.
var aim_error := 0.022
var main: Node
var player: Player
var t := 0.0
var damage_taken := 0.0

var _target: Enemy
var _seen_for := 0.0
var _error := Vector2.ZERO
var _error_t := 0.0
var _path := PackedVector3Array()
var _path_i := 0
var _repath := 0.0
var _hide := false
var _fetching := false
## Dano sofrido por tipo de inimigo.
var _by_kind := {}
## Há quanto tempo um laser está nele.
var _lased := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--erro="):
			aim_error = float(arg.trim_prefix("--erro="))
		elif arg.begins_with("--arma="):
			Game.primary = int(arg.trim_prefix("--arma="))
	Game.mission = 0
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.ready_to_play:
		await get_tree().process_frame
	player = main.player
	var last := player.health
	player.damaged.connect(_count_damage)
	var marks := {}
	while t < LIMIT and player.alive and not main.finished:
		await get_tree().physics_frame
		var delta := get_physics_process_delta_time()
		t += delta
		damage_taken += maxf(last - player.health, 0.0)
		last = player.health
		_play(delta)
		var step: String = DesertMission.Step.keys()[main.mission.step]
		if not marks.has(step):
			marks[step] = int(t)
	var result := "VENCEU" if main.finished and player.alive else ("MORREU" if not player.alive else "TEMPO")
	print("BOT %s em %d s | etapa %s | abates %d | dano %d %s | munição %d | %s" % [result, t,
		DesertMission.Step.keys()[main.mission.step], main._kills, damage_taken, _by_kind,
		player.weapon.ammo + player.weapon.reserve, marks])
	if result == "TEMPO":
		print("BOT   parado em %s | vida %d | escondido %s | busca munição %s | aviso '%s'" % [
			player.global_position.round(), player.health, _hide, _fetching, player.prompt])
		if _target:
			print("BOT   alvo em %s | estado %s | vê o jogador %s | disparando %s | atirador fixo %s | vida %d" % [
				_target.global_position.round(), Enemy.State.keys()[_target.state], _target.sees_player(),
				_target._firing, _target.stationary, _target.health])
	get_tree().quit()


func _play(delta: float) -> void:
	var m: DesertMission = main.mission
	if player.seat:
		_move(Vector3.ZERO)
		Input.action_release("fire")
		return
	_pick_target(delta)
	# Ferido, abaixa e espera recuperar antes de seguir.
	if player.health < 40.0:
		_hide = true
	elif player.health > 85.0:
		_hide = false

	var laser: bool = main.enemies.any(func(e: Enemy) -> bool: return e.aiming > 0.0)
	_lased = _lased + delta if laser else 0.0
	var goal := m.landing()
	if m.step == DesertMission.Step.CAMP:
		goal = main.world.radio_point if m._radio.enabled else main.world.docs_point
		if m._fuse > 0.0:
			goal = main.world.docs_point
	# Com pouca munição, passa antes na caixa mais próxima; sem nenhuma, usa a pistola.
	var primary := player.weapon.guns[0]
	var left := primary.ammo + primary.reserve
	var full := float(left) / (primary.mag_size + primary.max_reserve)
	if full > 0.55:
		_fetching = false
	elif full < 0.28:
		_fetching = true
	if _fetching:
		var best := INF
		for p: Vector3 in main.world.ammo_points:
			var d := p.distance_to(player.global_position)
			if d < best:
				best = d
				goal = p
	player.weapon.select(1 if left == 0 else 0)
	var flat := Vector2(goal.x - player.global_position.x, goal.z - player.global_position.z).length()
	# Só usa a tecla quando não há ninguém atirando nele.
	var using := player.prompt.contains("[E]") and not player.prompt.contains("munição") and _target == null
	if _fetching and player.prompt.contains("munição"):
		using = true
	_hold("interact", using)

	# Sem uma bala sequer, corre para a caixa em vez de encarar.
	var empty := left == 0 and player.weapon.guns[1].ammo + player.weapon.guns[1].reserve == 0
	if _target and not empty:
		_fight(delta)
		var side := Vector3(cos(t * 1.4), 0, sin(t * 0.9))
		_move(Vector3.ZERO if _hide else side * 0.8)
	elif _hide and _lased > REACTION:
		_hold("fire", false)
	elif _hide or using or flat < 1.2:
		_hold("fire", false)
		_move(Vector3.ZERO)
	else:
		_hold("fire", false)
		_walk(goal, delta)
	# Com o laser em cima, larga o que está fazendo e anda de lado.
	if _lased > REACTION:
		_hold("interact", false)
		_move(Basis(Vector3.UP, player.yaw) * (Vector3.RIGHT if fmod(t, 6.0) < 3.0 else Vector3.LEFT))
	_hold("crouch", _hide and _lased <= REACTION)
	if player.weapon.ammo < maxi(player.weapon.gun.mag_size / 3, 1) and _target == null:
		_hold("reload", true)
	else:
		_hold("reload", false)


func _count_damage(from: Vector3) -> void:
	for e: Enemy in main.enemies:
		if e.global_position.distance_to(from) < 0.5:
			var kind: String = Enemy.Kind.keys()[e.kind]
			_by_kind[kind] = _by_kind.get(kind, 0) + 1


func _pick_target(delta: float) -> void:
	var best: Enemy = null
	var best_dist := 55.0
	for e: Enemy in main.enemies:
		var d := e.global_position.distance_to(player.global_position)
		if d < best_dist and _visible(e):
			best = e
			best_dist = d
	if best != _target:
		_target = best
		_seen_for = 0.0
	_seen_for += delta


func _visible(e: Enemy) -> bool:
	var q := PhysicsRayQueryParameters3D.create(player.camera.global_position,
		e.global_position + Vector3(0, 1.3, 0), Game.LAYER_WORLD)
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _fight(delta: float) -> void:
	_error_t -= delta
	if _error_t <= 0.0:
		_error_t = 0.3
		# A luneta aumenta o alvo, e o erro da mão diminui junto.
		var error := aim_error * minf(player.camera.fov / 52.0, 1.0)
		_error = Vector2(randfn(0, error), randfn(0, error))
	var to := _target.global_position + Vector3(0, 1.15, 0) - player.camera.global_position
	var yaw := atan2(-to.x, -to.z) + _error.x
	var pitch := atan2(to.y, Vector2(to.x, to.z).length()) + _error.y
	var speed := 5.5 * delta
	player.yaw = rotate_toward(player.yaw, yaw, speed)
	player.pitch = rotate_toward(player.pitch, pitch, speed)
	var lined := absf(angle_difference(player.yaw, yaw)) < 0.03
	_hold("aim", true)
	# Rajadas curtas, com pausa para controlar o recuo.
	var pulse := fmod(t, 0.8) < 0.45 if player.weapon.gun.automatic else fmod(t, 0.3) < 0.15
	_hold("fire", lined and _seen_for > REACTION and pulse)


func _walk(goal: Vector3, delta: float) -> void:
	_hold("aim", false)
	_repath -= delta
	if _repath <= 0.0:
		_repath = 1.0
		_path = NavigationServer3D.map_get_path(player.get_world_3d().navigation_map, player.global_position, goal, true)
		_path_i = 0
	while _path_i < _path.size() and Vector2(_path[_path_i].x - player.global_position.x,
			_path[_path_i].z - player.global_position.z).length() < 0.6:
		_path_i += 1
	var next := goal if _path_i >= _path.size() else _path[_path_i]
	var dir := next - player.global_position
	dir.y = 0.0
	player.yaw = rotate_toward(player.yaw, atan2(-dir.x, -dir.z), 6.0 * delta)
	player.pitch = rotate_toward(player.pitch, 0.0, 3.0 * delta)
	_hold("sprint", main.mission.step == DesertMission.Step.SIGNAL)
	_move(dir.normalized())


func _move(dir: Vector3) -> void:
	var local := Basis(Vector3.UP, -player.yaw) * dir
	Input.action_press("move_right", maxf(local.x, 0.0))
	Input.action_press("move_left", maxf(-local.x, 0.0))
	Input.action_press("move_back", maxf(local.z, 0.0))
	Input.action_press("move_forward", maxf(-local.z, 0.0))


func _hold(action: String, on: bool) -> void:
	if on != Input.is_action_pressed(action):
		if on:
			Input.action_press(action)
		else:
			Input.action_release(action)
