extends Node
## Teste do treinamento de veículos. Um robô faz as provas só com as teclas e o olhar do jogador.
## Uso: godot --path . res://tests/training.tscn -- --test --part=tank (ou menu, heli, jet, views)

const Kind := VehicleTraining.Kind
const Mode := VehicleTraining.Mode

var main: Node
var player: Player
var world: BaseWorld
var mission: BaseMission
var drills: VehicleTraining
var failures := 0
## Quando cada etapa da prova terminou.
var _laps: Array[String] = []
var _held := {}
var _shot_cd := 0.0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://tests/out")
	Game.mission = Game.BASE
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.ready_to_play:
		await get_tree().process_frame
	player = main.player
	world = main.world
	mission = main.mission
	drills = mission.drills
	await wait(0.4)
	var parts := {"menu": _menu, "tank": _tank, "heli": _heli, "jet": _jet, "views": _views}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			await parts[arg.trim_prefix("--part=")].call()
	for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for sound in get_tree().root.find_children("*", kind, true, false):
			sound.stop()
	get_tree().paused = true
	for i in 6:
		OS.delay_msec(20)
		await get_tree().process_frame
	print("RESULTADO: ", "OK" if failures == 0 else "%d FALHA(S)" % failures)
	get_tree().quit(failures)


func check(what: String, ok: bool, detail := "") -> void:
	print("[ok]    " if ok else "[FALHA] ", what, "  ", detail)
	if not ok:
		failures += 1


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func tick() -> float:
	await get_tree().physics_frame
	return get_physics_process_delta_time()


## As teclas só mudam no quadro seguinte: quem está apertada fica anotada aqui.
func hold(action: String, on: bool) -> void:
	if on == _held.get(action, false):
		return
	_held[action] = on
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = on
	Input.parse_input_event(ev)


func tap(action: String) -> void:
	hold(action, true)
	await wait(0.1)
	hold(action, false)
	await wait(0.1)


func axis(plus: String, minus: String, value: float) -> void:
	hold(plus, value > 0.25)
	hold(minus, value < -0.25)


func let_go() -> void:
	for action: String in ["move_forward", "move_back", "move_left", "move_right", "jump", "crouch", "fire", "aim", "sprint", "grenade"]:
		hold(action, false)


func shot(file: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/out/%s.png" % file)


func place(pos: Vector3, target: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	look(target, 99.0)


## Vira o olhar para o alvo, no máximo `most` radianos de uma vez, como quem usa o mouse.
func look(target: Vector3, most := 0.12) -> float:
	var eye := player.camera.global_position if player.vehicle else player.global_position + Vector3(0, 1.62, 0)
	var to := target - eye
	player.yaw = rotate_toward(player.yaw, atan2(-to.x, -to.z), most)
	player.pitch = rotate_toward(player.pitch, atan2(to.y, Vector2(to.x, to.z).length()), most)
	return (Basis.from_euler(Vector3(player.pitch, player.yaw, 0)) * Vector3.FORWARD).angle_to(to)


func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func walk_to(target: Vector3, limit := 12.0) -> bool:
	var t := 0.0
	hold("move_forward", true)
	while t < limit and flat(target - player.global_position).length() > 0.7:
		var to := target - player.global_position
		player.yaw = atan2(-to.x, -to.z)
		player.pitch = 0.0
		t += await tick()
	hold("move_forward", false)
	return t < limit


func panel() -> TrainingPanel:
	return main.hud.panel as TrainingPanel


## Se a tela cabe em 1600 x 900, depois de os textos se acomodarem à largura.
func fits(what: String) -> void:
	for i in 4:
		await get_tree().process_frame
	var size: Vector2 = panel().get_child(0).get_combined_minimum_size() if panel() else Vector2(0, main.hud.screen.tall())
	check("cabe na tela: " + what, size.x <= 1600.0 and size.y <= 900.0, str(size))


func pilot_marks(name: String) -> void:
	_laps.append("%s %s" % [name, Career.lap(drills.time)])


# --- Lugar, tela e saída -----------------------------------------------------

func _menu() -> void:
	var field := world.field
	check("começa na ilha", mission.place == "Ilha")
	check("aponta o treino a quem não o conhece", main.hud.markers.any(func(m: Dictionary) -> bool: return m.text == "Treino de veículos"))
	check("só o porta-aviões conta como blindado", get_tree().get_nodes_in_group("armor").size() == 1)
	# A pé, da pista da ilha até o balcão do instrutor
	place(Vector3(158, 4.1, 26), Vector3(214, 5, 26))
	for step: Array in [[Vector3(186, 4, 25), "saída da ilha"], [Vector3(212, 4, 25), "aterro"], [Vector3(222, 4, 25), "entre os balizadores"], [TrainingField.spot(Vector3(-112, 0, 15)), "balcão"]]:
		check("a pé: " + step[1], await walk_to(step[0]), str(player.global_position.round()))
	check("reconhece o campo", mission.place == BaseMission.FIELD and BaseMission.FIELD in Progress.visited, mission.place)
	check("arma guardada no campo", player.weapon.holstered)
	look(TrainingField.spot(TrainingField.BOOTH) + Vector3.UP * 1.2, 9.0)
	await wait(0.3)
	check("oferece o treino", player.prompt.contains("treino de veículos"), player.prompt)
	await tap("interact")
	check("abre a tela de treino", panel() != null and get_tree().paused)
	for which: Kind in [Kind.TANK, Kind.HELI, Kind.JET]:
		panel()._kind = which
		panel()._fill()
		await fits(VehicleTraining.COURSES[which].title)
	main._resume()
	check("fecha a tela", panel() == null and not get_tree().paused and not drills.active())

	# Cada veículo abre a tela já nele, sem nada trancado
	for spot: Array in [[TrainingField.spot(TrainingField.TANK_STAND + Vector3(4, 0.1, 0)), TrainingField.TANK_STAND, Kind.TANK, "tanque"],
			[TrainingField.spot(TrainingField.PAD_A + Vector3(0, 0.1, -5)), TrainingField.PAD_A, Kind.HELI, "helicóptero"]]:
		place(spot[0], TrainingField.spot(spot[1]) + Vector3.UP)
		await wait(0.3)
		check("oferece o " + spot[3], player.prompt.contains(spot[3]), player.prompt)
		await tap("interact")
		check("tela já no " + spot[3], panel() != null and panel()._kind == spot[2])
		main._resume()
	mission.transfer(true)
	place(VehicleTraining.DECK_POST + Vector3(1.5, 0.1, 1.5), VehicleTraining.DECK_POST + Vector3.UP)
	await wait(0.3)
	check("oferece o caça no convés", player.prompt.contains("caça"), player.prompt)
	await tap("interact")
	check("tela já no caça", panel() != null and panel()._kind == Kind.JET)
	panel().chosen.emit(Kind.TANK, Mode.LESSON, 2)
	await wait(0.4)
	check("começa pelo exercício escolhido", drills.active() and player.vehicle is Tank and drills._is("moveis") and drills._targets.size() == 5)
	check("mesmos números da missão", player.vehicle.max_health >= 1000.0 and is_equal_approx(player.vehicle.shell_damage, 270.0))

	# O golpe fatal refaz o veículo
	player.vehicle.take_damage(99999.0, player.global_position + Vector3(5, 0, 0))
	await wait(0.2)
	check("ninguém é destruído no treino", player.alive and player.vehicle.alive and player.vehicle.health == player.vehicle.max_health)
	check("fora da prova, erro não custa tempo", drills.faults == 0.0)

	# Pausa: refazer, trocar e encerrar
	main._pause()
	await fits("pausa do treino")
	drills.restart()
	await wait(0.3)
	check("recomeça", drills.active() and not get_tree().paused and drills._targets.all(func(t: TrainingTarget) -> bool: return t.alive))
	main._pause()
	drills.choose()
	check("troca de exercício pela pausa", panel() != null and panel()._kind == Kind.TANK)
	panel().chosen.emit(Kind.HELI, Mode.FREE, 0)
	await wait(0.3)
	check("troca de veículo", player.vehicle is Chopper and drills.mode == Mode.FREE)
	check("um veículo de cada por vez", get_tree().get_nodes_in_group("armor").filter(func(a: Armor) -> bool: return a is Vehicle).size() == 1)
	check("o tanque volta para a vaga", drills._parked.has(Kind.TANK) and not drills._parked.has(Kind.HELI))
	# Sair com E encerra o treino
	await tap("interact")
	await wait(0.2)
	check("sair encerra", not drills.active() and player.vehicle == null and drills._parked.size() == 2)
	check("fica junto da vaga", player.global_position.distance_to(TrainingField.spot(TrainingField.PAD_A)) < 14.0 and absf(player.global_position.y - 4.0) < 0.3, str(player.global_position))
	check("nada sobra do treino", get_tree().get_nodes_in_group("armor").size() == 1 and player.interactables.all(func(i: Interactable) -> bool: return not i.action.begins_with("entrar")))
	drills.start(Kind.JET, Mode.LESSON, 0)
	await wait(0.2)
	check("a pista fica livre para o caça", not world.traffic.deck_busy() and player.vehicle is Jet)
	main._pause()
	drills.quit()
	await wait(0.4)
	check("encerra pela pausa, no convés", not drills.active() and player.is_on_floor() and player.global_position.y > 16.8, str(player.global_position))
	check("o convés volta ao normal", world.traffic.jets.all(func(j: DeckJet) -> bool: return j.timer < 60.0))
	place(Vector3(0.6, 17.1, 33), Vector3(0.6, 18, 0))
	await wait(0.3)
	check("as missões seguem abertas", mission.world.island != null and not mission._departing)
	# Medalha das três provas e gravação
	var won: Array[String] = []
	for id: String in Career.TRIALS:
		check("sem as três provas, sem medalha", "Piloto Completo" not in won)
		won = Progress.record_trial(id, Career.TRIALS[id][0] - 5.0)
	check("ouro nas três provas vale medalha", "Piloto Completo" in won, str(won))
	Progress.learn("tanque_pista")
	var path := "user://teste_treino_%d.cfg" % OS.get_process_id()
	var saved := Progress.save_to(path)
	Progress.trials.clear()
	Progress.lessons.clear()
	check("tempos e exercícios voltam da gravação", saved and Progress.load_from(path) and Progress.golds() == 3 and "tanque_pista" in Progress.lessons)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	main._pause()
	await fits("pausa da base")
	check("atalho na pausa da base", main.hud.screen._items.any(func(i: Array) -> bool: return i[0] == "Treinamento de veículos"))
	main._resume()


# --- Provas ------------------------------------------------------------------

func _run_trial(which: Kind, pilot: Callable, limit: float) -> void:
	Progress.trials.clear()
	Progress.lessons.clear()
	drills.start(which, Mode.TRIAL)
	await wait(0.5)
	check("o relógio espera o primeiro movimento", drills.time == 0.0)
	var t := 0.0
	var at := 0
	var titles: Array = drills.course().drills
	while drills.mode == Mode.TRIAL and drills._rest <= 0.0 and t < limit:
		if drills.drill != at:
			pilot_marks(titles[at].id)
			at = drills.drill
		pilot.call(get_physics_process_delta_time())
		t += await tick()
		if "--passos" in OS.get_cmdline_user_args() and Engine.get_physics_frames() % 120 == 0:
			print("%.0f s | %s %d | %s vel %s | %s" % [t, titles[drills.drill].id, drills._at, player.vehicle.global_position.round(), player.vehicle.velocity.round(), _held.keys().filter(func(k: String) -> bool: return _held[k])])
	let_go()
	var id: String = drills.course().id
	pilot_marks(titles[-1].id)
	check("termina a prova", Progress.trials.has(id), "%s | erros %d s | parou em %s %d | %s" % [
		Career.lap(drills.time), drills.faults, drills.course().drills[drills.drill].id, drills._at, ", ".join(_laps)])
	if not Progress.trials.has(id):
		print("        em ", player.vehicle.global_position.round(), " vel ", player.vehicle.velocity.length())
		return
	check("grava o tempo com os erros", is_equal_approx(Progress.trials[id], drills.time + drills.faults))
	print("        medalha: ", Career.GRADES[Career.grade(id, Progress.trials[id])] if Career.grade(id, Progress.trials[id]) >= 0 else "nenhuma")
	var best: float = Progress.trials[id]
	Progress.record_trial(id, best + 30.0)
	check("tempo pior não apaga o recorde", is_equal_approx(Progress.trials[id], best))


func _next_marks() -> Vector3:
	return drills._rings[mini(drills._at, drills._rings.size() - 1)].global_position


func _living() -> Array:
	return drills._targets.filter(func(t: TrainingTarget) -> bool: return t.alive and t._rise >= 1.0)


# --- Tanque ------------------------------------------------------------------

func _tank() -> void:
	await _run_trial(Kind.TANK, _drive_tank, 200.0)
	check("a prova vira treino livre", await _wait_free())
	var t: Tank = player.vehicle
	# No treino livre, o alvo volta
	var target: TrainingTarget = drills._targets[0]
	target.direct_hit(500.0, t.global_position, target.center())
	check("alvo cai", not target.alive)
	await wait(6.0)
	check("alvo volta", target.alive and target.is_in_group("armor"))
	check("bala não derruba o alvo", not target.take_bullet(50.0, t.global_position))
	check("mostra onde mirar nos alvos", drills._targets.any(func(a: TrainingTarget) -> bool: return a.velocity.length() > 4.0))
	# Cone derrubado só conta na prova da pista
	drills.start(Kind.TANK, Mode.TRIAL)
	await wait(0.2)
	get_tree().get_nodes_in_group("crushable").filter(func(c: Crushable) -> bool: return c.get_parent() == world.field._props)[0].crush(Vector3.FORWARD)
	check("cone derrubado soma segundos", drills.faults == VehicleTraining.CONE_FAULT)
	drills.start(Kind.TANK, Mode.LESSON, 0)
	await wait(0.2)
	var cones := world.field._props.get_children().filter(func(c: Crushable) -> bool: return c.is_in_group("crushable")).size()
	check("a pista é refeita", drills.faults == 0.0 and cones == 20, str(cones))
	# O portão segura o tanque, mas não quem está a pé
	t = player.vehicle
	t.global_position = TrainingField.spot(Vector3(-118, 0, 26))
	t.rotation.y = PI / 2.0
	player.yaw = PI / 2.0
	hold("move_forward", true)
	await wait(3.0)
	let_go()
	check("o tanque não sai do campo", t.global_position.x > 213.0, "x=%.1f" % t.global_position.x)
	drills.stop()


func _wait_free() -> bool:
	for i in 300:
		await tick()
		if drills.mode == Mode.FREE:
			return true
	return false


func _drive_tank(delta: float) -> void:
	var tank: Tank = player.vehicle
	if drills._is("pista"):
		var goal := _next_marks()
		var ring := drills._rings[mini(drills._at, drills._rings.size() - 1)]
		var ahead := flat(-ring.global_basis.z).normalized()
		var dist := flat(goal - tank.global_position).length()
		goal += ahead * (3.0 if dist < 9.0 else -2.0)
		var to := goal - tank.global_position
		var off := angle_difference(tank.rotation.y, atan2(-to.x, -to.z))
		player.yaw = rotate_toward(player.yaw, tank.rotation.y, 2.5 * delta)
		player.pitch = 0.0
		hold("move_left", off > 0.07)
		hold("move_right", off < -0.07)
		hold("move_forward", absf(off) < 0.75)
		return
	axis("move_left", "move_right", 0.0)
	hold("move_forward", false)
	var foes := _living()
	if foes.is_empty():
		hold("fire", false)
		return
	foes.sort_custom(func(a: Armor, b: Armor) -> bool: return a.center().distance_to(tank.center()) < b.center().distance_to(tank.center()))
	var prey: TrainingTarget = foes[0]
	var flight := prey.center().distance_to(tank.center()) / tank.shell_speed
	look(prey.center() + prey.velocity * flight, 2.2 * delta)
	hold("fire", tank.on_target(0.012) and tank.reload_left <= 0.0)


# --- Helicóptero -------------------------------------------------------------

func _heli() -> void:
	var bumps: Array[String] = []
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Chopper:
			n.bumped.connect(func() -> void: bumps.append("%s em %s" % [drills.course().drills[drills.drill].id, (n.global_position - TrainingField.ORIGIN).round()])))
	await _run_trial(Kind.HELI, _fly_heli, 200.0)
	print("        batidas: ", ", ".join(bumps))
	check("a prova vira treino livre", await _wait_free())
	var c: Chopper = player.vehicle
	hold("aim", true)
	await wait(2.6)
	hold("aim", false)
	await wait(0.1)
	check("os foguetes não acabam", c.rockets == Chopper.ROCKETS, str(c.rockets))
	# A área de voo segura o helicóptero sobre o campo
	c.global_position = TrainingField.spot(Vector3(-110, 30, 80))
	player.yaw = PI / 2.0
	hold("move_forward", true)
	await wait(6.0)
	hold("move_forward", false)
	check("não sai do campo", c.global_position.x > 200.0, "x=%.1f" % c.global_position.x)
	drills.start(Kind.HELI, Mode.TRIAL)
	await wait(0.2)
	c = player.vehicle
	c.bumped.emit()
	check("batida soma segundos", drills.faults == VehicleTraining.BUMP_FAULT)
	c.take_damage(9999.0, c.global_position)
	check("veículo refeito soma segundos", drills.faults == VehicleTraining.BUMP_FAULT + 10.0 and c.alive)
	drills.stop()


func _fly_heli(delta: float) -> void:
	var c: Chopper = player.vehicle
	hold("aim", false)
	if drills._is("pouso"):
		if not drills._climbed:
			hold("jump", true)
			return
		var pad := TrainingField.spot(TrainingField.PAD_B)
		var left := _go(c, Vector3(pad.x, maxf(c.global_position.y, 18.0), pad.z), delta)
		axis("jump", "crouch", -1.0 if left < 5.0 else 0.0)
	elif drills._is("pairar"):
		_go(c, _next_marks() - Vector3.UP * 1.7, delta)
	elif drills._is("argolas"):
		var ring := drills._rings[mini(drills._at, drills._rings.size() - 1)]
		var ahead := flat(-ring.global_basis.z).normalized()
		var goal := ring.global_position - Vector3.UP * 1.7
		var off := flat(c.global_position - goal)
		var along := off.dot(ahead)
		# Primeiro alinha com o eixo da argola, depois atravessa.
		var side := (off - ahead * along).length()
		if along < 0.0 and side < 3.0 or along > -3.0 and side < 5.0:
			_go(c, goal + ahead * 14.0, delta, true)
		else:
			_go(c, goal - ahead * 15.0, delta)
	else:
		var foes := _living()
		if foes.is_empty():
			return
		foes.sort_custom(func(a: Armor, b: Armor) -> bool: return a.center().distance_to(c.center()) < b.center().distance_to(c.center()))
		var prey: TrainingTarget = foes[0]
		var dist := prey.center().distance_to(c.center())
		var away := flat(c.global_position - prey.center()).normalized()
		var stand := prey.center() + away * 55.0
		stand.y = TrainingField.ORIGIN.y + 24.0
		axis("jump", "crouch", (stand.y - c.global_position.y) / 2.0 if absf(stand.y - c.global_position.y) > 2.0 else 0.0)
		var off := look(prey.center() + prey.velocity * dist / Chopper.ROCKET_SPEED - Vector3.UP, 2.4 * delta)
		axis("move_forward", "move_back", clampf((dist - 70.0) / 10.0, -1.0, 1.0))
		axis("move_right", "move_left", 0.0)
		hold("aim", dist < 110.0 and off < 0.03)


## Leva o helicóptero até um ponto olhando para onde vai. Devolve a distância na horizontal.
func _go(c: Chopper, to: Vector3, delta: float, through := false) -> float:
	var off := to - c.global_position
	var left := flat(off).length()
	if left > 6.0:
		player.yaw = rotate_toward(player.yaw, atan2(-off.x, -off.z), 2.4 * delta)
	player.pitch = rotate_toward(player.pitch, -0.1, delta)
	# Conta com o quanto ainda desliza até parar.
	var local := Basis(Vector3.UP, player.yaw).inverse() * (flat(off) - flat(c.velocity) * (0.25 if through else 0.75))
	axis("move_right", "move_left", local.x if absf(local.x) > 0.8 else 0.0)
	axis("move_forward", "move_back", -local.z if absf(local.z) > 0.8 else 0.0)
	var up := off.y - c.velocity.y * 0.35
	axis("jump", "crouch", up if absf(up) > 0.7 else 0.0)
	return left


# --- Caça --------------------------------------------------------------------

func _jet() -> void:
	await _run_trial(Kind.JET, _fly_jet, 300.0)
	check("a prova vira treino livre", await _wait_free())
	await wait(0.3)
	var j: Jet = player.vehicle
	check("volta para a catapulta", j.phase == Jet.Phase.PARKED and absf(j.global_position.z - Carrier.CATAPULT.y) < 1.0, str(j.global_position))
	hold("move_forward", true)
	await wait(5.0)
	hold("move_forward", false)
	check("decola de novo", j.phase == Jet.Phase.FLYING)
	var prey: Jet = drills._flyers[0]
	for i in 6:
		j.launch_missile(prey)
		await tick()
		await tick()
	check("os mísseis não acabam", j.missiles == Jet.MISSILES, str(j.missiles))
	check("o porta-aviões não sofre com o treino", world.carrier.health == world.carrier.max_health)
	drills.stop()
	await wait(0.3)
	check("encerrar no ar devolve ao convés", player.is_on_floor() and player.vehicle == null and world.traffic.jets[0].timer < 60.0)


func _fly_jet(delta: float) -> void:
	var j: Jet = player.vehicle
	_shot_cd -= delta
	hold("fire", false)
	hold("aim", false)
	hold("sprint", false)
	hold("grenade", j.threat == Aircraft.Threat.MISSILE and j.flares_left <= 0.0)
	if j.phase != Jet.Phase.FLYING:
		axis("move_forward", "move_back", 1.0 if drills._is("decolagem") else 0.0)
		return
	if drills._is("decolagem"):
		_turn(j.center() + Vector3(0, 60, -300), delta, 1.0)
	elif drills._is("manobras"):
		var ring := drills._rings[mini(drills._at, drills._rings.size() - 1)]
		var ahead := -ring.global_basis.z
		var dist := ring.global_position.distance_to(j.center())
		var goal := ring.global_position - ahead * clampf(dist * 0.35, 0.0, 130.0)
		var off := _turn(goal, delta, 0.3 if dist > 260.0 else 0.0)
		hold("sprint", off > 0.6)
	elif drills._is("pouso"):
		if j.can_land():
			_turn(world.carrier.touchdown() + Vector3(0, 30, 0), delta, -1.0)
			return
		var touch := world.carrier.touchdown()
		var at := j.global_position - touch
		var gate := touch + SeaMission.APPROACH + Vector3(0, 0, 160)
		if at.z < 300.0:
			gate = touch + Vector3(500.0 * signf(at.x + 0.1), 120, 900)
		_turn(gate, delta, 0.6 if gate.distance_to(j.global_position) > 600.0 else -0.3)
	else:
		if drills._flyers.is_empty():
			_turn(j.center() - j.global_basis.z * 300.0, delta, 0.0)
			return
		var foes := drills._flyers.duplicate()
		foes.sort_custom(func(a: Jet, b: Jet) -> bool: return a.center().distance_to(j.center()) < b.center().distance_to(j.center()))
		var prey: Jet = foes[0]
		var dist := prey.center().distance_to(j.center())
		var off := _turn(prey.center(), delta, 1.0 if dist > 650.0 else (-0.6 if dist < 260.0 else 0.0))
		hold("fire", off < 0.05 and dist < 520.0 and not j.overheated)
		if j.lock >= 1.0 and _shot_cd <= 0.0 and dist < 750.0:
			_shot_cd = 2.4
			hold("aim", true)


func _turn(at: Vector3, delta: float, power: float) -> float:
	axis("move_forward", "move_back", power)
	return look(at, 2.4 * delta)


# --- Imagens -----------------------------------------------------------------

func _views() -> void:
	player.weapon.holstered = true
	var over := Camera3D.new()
	over.far = 3000.0
	add_child(over)
	over.make_current()
	main.hud._canvas.visible = false
	for view: Array in [["vista_geral", Vector3(-250, 150, 160), Vector3(-10, 0, 0)], ["pista", Vector3(-140, 60, -140), Vector3(-20, 0, -70)],
			["entrada", Vector3(-172, 9, 34), Vector3(-125, 3, 24)], ["baia", Vector3(-84, 7, 30), Vector3(-112, 1.5, 4)],
			["helis", Vector3(-20, 34, 100), Vector3(40, 12, 10)], ["leste", Vector3(150, 60, 60), Vector3(30, 0, -30)]]:
		over.look_at_from_position(TrainingField.ORIGIN + view[1], TrainingField.ORIGIN + view[2])
		await wait(0.4)
		await shot("treino_" + view[0])
	over.queue_free()
	player.camera.make_current()
	main.hud._canvas.visible = true
	for which: Kind in [Kind.TANK, Kind.HELI, Kind.JET]:
		main.open_panel(TrainingPanel.new(which))
		await get_tree().process_frame
		await get_tree().process_frame
		await shot("treino_painel_%d" % which)
		main._resume()
	place(TrainingField.spot(Vector3(-112, 0.1, 20)), TrainingField.spot(Vector3(-112, 2, 0)))
	await wait(0.5)
	await shot("treino_balcao")
	for scene: Array in [[Kind.TANK, 0, "tanque_pista", 1.0], [Kind.TANK, 1, "tanque_torre", 1.2], [Kind.TANK, 2, "tanque_moveis", 1.6],
			[Kind.HELI, 0, "heli_pouso", 1.0], [Kind.HELI, 1, "heli_pairar", 1.0], [Kind.HELI, 2, "heli_argolas", 0.8], [Kind.HELI, 3, "heli_foguetes", 1.2],
			[Kind.JET, 0, "caca_decolagem", 0.8], [Kind.JET, 1, "caca_manobras", 0.8], [Kind.JET, 2, "caca_misseis", 1.6], [Kind.JET, 3, "caca_combate", 3.0], [Kind.JET, 4, "caca_pouso", 1.0]]:
		drills.start(scene[0], Mode.LESSON, scene[1])
		player.third_person = scene[0] != Kind.JET or scene[1] % 2 == 0
		if scene[2] == "tanque_moveis":
			look(drills._targets[1].center(), 9.0)
		elif scene[2] == "heli_foguetes":
			look(drills._targets[0].center(), 9.0)
		await wait(scene[3])
		await shot("treino_" + scene[2])
	drills.start(Kind.TANK, Mode.TRIAL)
	await wait(0.5)
	main._pause()
	await get_tree().process_frame
	await shot("treino_pausa")
	main._resume()
