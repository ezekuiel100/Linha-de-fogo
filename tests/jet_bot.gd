extends Node
## Robô que joga a missão do mar. Como o bot.gd, não aprova nem reprova: mede a dificuldade.
## Uso: tests/bot.sh 8 0.015 jet_bot

const LIMIT := 480.0

## Erro de mira em radianos; o tempo de reação aos mísseis cresce junto.
var aim_error := 0.015
var main: Node
var player: Player
var mission: SeaMission
var jet: Jet
var t := 0.0

var _error := Vector2.ZERO
var _error_t := 0.0
var _alarm_t := 0.0
var _fire_cd := 0.0
var _leaving := false
var _side := 1.0
var _before := 0.0
var _by_source := {}
var _shots := 0
var _tapped := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--erro="):
			aim_error = float(arg.trim_prefix("--erro="))
	Game.mission = 3
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.ready_to_play:
		await get_tree().process_frame
	player = main.player
	mission = main.mission
	jet = mission.jet
	player.enter(jet)
	_before = jet.health
	jet.damaged.connect(_on_damaged)
	var marks := {}
	var lowest := jet.health
	while t < LIMIT and player.alive and not main.finished:
		await get_tree().physics_frame
		var delta := get_physics_process_delta_time()
		t += delta
		_before = jet.health
		lowest = minf(lowest, jet.health)
		if player.alive:
			_play(delta)
		var step: String = SeaMission.Step.keys()[mission.step]
		if mission.step == SeaMission.Step.RAID:
			step += str(mission._wave)
		if not marks.has(step):
			marks[step] = int(t)
	var won: bool = main.finished and player.alive and mission.carrier.alive
	var result := "VENCEU" if won else ("MORREU" if not player.alive else ("NAVIO PERDIDO" if not mission.carrier.alive else "TEMPO"))
	print("BOT %s em %d s | etapa %s | abates %d | vida mínima %d | porta-aviões %d%% | mísseis %d | dano %s | %s" % [result, t,
		SeaMission.Step.keys()[mission.step], main._wrecks, lowest, roundi(100.0 * mission.carrier.health / mission.carrier.max_health), _shots, _by_source, marks])
	if result == "TEMPO":
		print("BOT   em %s | vel %.0f | inimigos %d" % [jet.global_position.round(), jet.speed, mission.raiders.size()])
	get_tree().quit()


func _on_damaged(from: Vector3) -> void:
	var source := "batida"
	if jet.last_damage > 100.0:
		source = "míssil"
	elif from.distance_to(jet.global_position) > 30.0:
		source = "navio" if from.distance_to(mission.ship.global_position) < 80.0 else "caça"
	_by_source[source] = _by_source.get(source, 0) + int(_before - jet.health)
	_before = jet.health


func _play(delta: float) -> void:
	_fire_cd -= delta
	_alarm_t = _alarm_t + delta if jet.threat == Aircraft.Threat.MISSILE else 0.0
	_hold("grenade", _alarm_t > 0.6 + aim_error * 20.0 and jet.flares_left <= 0.0)
	_hold("sprint", _alarm_t > 0.9 + aim_error * 20.0 and jet.flares_left > 0.0 and jet.flares_left < 6.0)
	_hold("fire", false)
	if _tapped:
		_hold("aim", false)
		_tapped = false
	if jet.phase != Jet.Phase.FLYING:
		_axis("move_forward", "move_back", 1.0 if mission.step < SeaMission.Step.LAND else 0.0)
		return
	match mission.step:
		SeaMission.Step.LAND:
			_land(delta)
		SeaMission.Step.SHIP:
			var near := mission.raiders.filter(func(r: Jet) -> bool: return r.center().distance_to(jet.center()) < 700.0)
			if near.is_empty():
				_strafe(delta)
			else:
				_dogfight(near[0], delta)
		_:
			var prey := _pick()
			if prey:
				_dogfight(prey, delta)
			else:
				_steer(Vector3(0, 220, -500), delta, 0.0)


## Bombardeiro mais perto do porta-aviões; o caça, só quando incomoda ou sobra.
func _pick() -> Jet:
	var best: Jet = null
	var best_score := INF
	for r in mission.raiders:
		var dist := r.center().distance_to(jet.center())
		var score := r.center().length() + dist * 0.6 + (0.0 if r.heavy else 1500.0)
		if not r.heavy and dist < 450.0:
			score = dist * 2.0
		if score < best_score:
			best = r
			best_score = score
	return best


func _dogfight(prey: Jet, delta: float) -> void:
	var to := prey.center() - jet.center()
	var dist := to.length()
	var ahead := -jet.global_basis.z
	var angle := ahead.angle_to(to)
	# Sem iscas e com um míssil chegando, foge na curva.
	if _alarm_t > 0.9 + aim_error * 20.0 and jet.flares_left > 0.0 and jet.flares_left < 6.0:
		_steer(jet.center() + jet.global_basis.x * _side * 300.0 + ahead * 60.0, delta, 0.0)
		return
	if dist < 90.0 and angle > 1.2:
		_side = 1.0 if randf() < 0.5 else -1.0
	_steer(prey.center() + prey.velocity * clampf(dist / 700.0, 0.0, 0.5) * (0.0 if dist < 500.0 else 1.0), delta,
		1.0 if dist > 500.0 else (-0.7 if dist < 230.0 or angle > 1.0 else 0.0))
	_shoot(prey, dist, delta)


func _shoot(prey: Armor, dist: float, _delta: float) -> void:
	var off := jet.wish_dir.angle_to(prey.center() - jet.center())
	_hold("fire", off < 0.05 and dist < 520.0 and not jet.overheated)
	if jet.lock >= 1.0 and jet.missiles > 0 and _fire_cd <= 0.0 and dist < 750.0:
		_fire_cd = 2.6
		_shots += 1
		_hold("aim", true)
		_tapped = true


## Passadas sobre o navio: mergulha atirando, sai de lado e volta.
func _strafe(delta: float) -> void:
	var ship := mission.ship
	var to := ship.center() - jet.center()
	var dist := to.length()
	if dist < 260.0:
		_leaving = true
	elif dist > 950.0:
		_leaving = false
	if _leaving or jet.health < 220.0:
		var flat := Vector3(-to.x, 0, -to.z).normalized()
		_steer(jet.center() + flat.rotated(Vector3.UP, 0.5 * _side) * 400.0 + Vector3(0, 60.0 if jet.global_position.y < 160.0 else 0.0, 0), delta, 1.0)
		return
	var goal: Armor = ship
	for p in ship.parts:
		if is_instance_valid(p) and p.alive and p is Radar:
			goal = p
	_steer(goal.center(), delta, 0.0)
	_shoot(goal, dist, delta)


func _land(delta: float) -> void:
	if jet.can_land():
		_steer(mission.carrier.touchdown() + Vector3(0, 30, 0), delta, -1.0)
		return
	var gate := mission.approach() + Vector3(0, 0, 160)
	var at := jet.global_position - mission.carrier.touchdown()
	# Vindo da frente do navio, dá a volta por fora.
	if at.z < 300.0:
		gate = mission.carrier.touchdown() + Vector3(500.0 * signf(at.x + 0.1), 120, 900)
	_steer(gate, delta, 0.6 if gate.distance_to(jet.global_position) > 600.0 else -0.3)


func _steer(at: Vector3, delta: float, power: float) -> void:
	_error_t -= delta
	if _error_t <= 0.0:
		_error_t = 0.5
		_error = Vector2(randfn(0, aim_error), randfn(0, aim_error))
	var to := at - player.camera.global_position
	player.yaw = rotate_toward(player.yaw, atan2(-to.x, -to.z) + _error.x, 2.6 * delta)
	player.pitch = rotate_toward(player.pitch, atan2(to.y, Vector2(to.x, to.z).length()) + _error.y, 1.8 * delta)
	_axis("move_forward", "move_back", power)


func _axis(plus: String, minus: String, value: float) -> void:
	Input.action_press(plus, maxf(value, 0.0))
	Input.action_press(minus, maxf(-value, 0.0))


func _hold(action: String, on: bool) -> void:
	if on != Input.is_action_pressed(action):
		if on:
			Input.action_press(action)
		else:
			Input.action_release(action)
