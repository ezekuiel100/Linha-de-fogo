extends Node
## godot --headless --path . res://tests/deployment.tscn -- --test
## O controlador sobrevive às trocas de cena para exercitar o embarque real.

var main: Node
var failures := 0
var elapsed := 0.0


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed > 160.0:
		push_error("Tempo esgotado no teste de embarque")
		get_tree().quit(2)


func _ready() -> void:
	if not Game.testing:
		get_tree().quit(2)
		return
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await _load()
	var base: BaseMission = main.mission
	_check("início na ilha", base.place == "Ilha" and main.player.is_on_floor())
	main.hud.show_title()
	base.title_view()
	await _photo("inicio")
	main.hud.screen.campaign.pressed.emit()
	await _photo("ilha")
	await _use(BaseWorld.Island.ORIGIN + BaseWorld.Island.PORT)
	_check("lancha até o navio", base.place == "Convés")
	await _use(BaseMission.SHUTTLE + Vector3.LEFT)
	_check("volta à ilha", base.place == "Ilha")
	await _use(BaseWorld.Island.ORIGIN + BaseWorld.Island.TABLE + Vector3.BACK * 2)
	_check("mesa de operações", get_tree().paused and main.hud.panel != null)
	for i in Gun.PRIMARIES.size():
		Progress.owned.append(Career.gun_id(i))
	for i in MissionList.ALL.size():
		main.hud.panel.mission_chosen.emit(i, i == 4)
		await get_tree().process_frame
		await get_tree().process_frame
		var panel := main.hud.panel as BaseMission.Planner
		var bounds: Rect2 = panel.get_child(0).get_global_rect()
		_check("planejamento cabe na tela %d" % i, bounds.end.y <= panel.size.y and bounds.end.x <= panel.size.x)
		panel.back.emit()
	main.hud.panel.mission_chosen.emit(0, true)
	var planner := main.hud.panel as BaseMission.Planner
	var buttons := planner.find_children("*", "CheckButton", true, false)
	buttons[2].button_pressed = false
	buttons[0].button_pressed = false
	_press("+2 granadas")
	_press("Escopeta")
	await _photo("plano")
	planner._confirm.pressed.emit()
	_check("só atirador no heliponto", base.world.island.team.get_child_count() == 1 and base.plan.roles == [1])
	base.open_map()
	main.hud.panel.mission_chosen.emit(0, false)
	main.hud.panel._route(1)
	main.hud.panel.closed.emit()
	_check("cancelar preserva o plano", base.plan.night and base.plan.route == Game.Plan.Route.HELI)
	await _photo("partida")
	await _use(base._boarding.pos + Vector3(2.7, -1, 0), true)
	await _wait(2.3)
	_check("voo com o atirador", main.trip._airframe.passengers.size() == 2)
	await _photo("voo")
	await _tap("camera")
	_check("câmera de passageiro", main.trip.alternate)
	await _photo("cabine")
	main._pause()
	var before: float = main.trip.elapsed
	await _wait(0.25)
	_check("pausa congela o voo", main.trip.elapsed == before)
	main._resume()
	_check("retoma a bordo", main.trip._camera.is_current())
	await _wait(3.5)
	await _photo("rota")
	await _load()
	await _wait(2.2)
	_check("chegada sem combate e sem contar tempo", main.trip != null and main._time == 0 and not main.enemies[0].can_process())
	await _photo("aproximacao")
	await _disembark()
	_check("oeste à noite", Game.night and main.player.position.x < -45)
	_check("esquadrão parcial", main.squad.members.size() == 1 and main.squad.members[0].role == SquadMember.Role.SNIPER)
	_check("kit de granadas", main.player.weapon.grenades == 5)
	_check("escopeta equipada", main.player.weapon.gun.shell_by_shell)
	main.player.pitch = -1.2
	await get_tree().process_frame
	main.squad._mark()
	_check("sem especialista", main.squad.target == null)
	main._finish(true)
	await _wait(0.8)
	main._to_base()
	await _load()
	_check("retorno leva os sobreviventes", main.trip != null and main.trip._airframe.passengers.size() == 2)
	await _wait(3.2)
	await _photo("retorno")
	await _disembark()
	_check("desembarca no heliponto", main.player.position.distance_to(BaseWorld.Island.ORIGIN + BaseWorld.Island.PAD) < 4)
	base = main.mission
	_check("retorno", Game.operation == null and base.place == "Ilha" and not Game.night)
	base.open_map()
	main.hud.panel.mission_chosen.emit(0, false)
	planner = main.hud.panel
	for b in planner.find_children("*", "CheckButton", true, false):
		b.button_pressed = false
	_press("Navio e caminhão  ·  Sul")
	_press("Fuzil")
	planner._confirm.pressed.emit()
	await _use(base._boarding.pos + Vector3(2.8, -1, 0), true)
	await _wait(2)
	await _photo("navio")
	await _load()
	await _wait(1)
	await _photo("caminhao")
	await _tap("jump")
	await _wait(0.2)
	_check("pular chegada estaciona o caminhão", not main.trip and is_equal_approx(main.mission.truck.position.z, 60.0))
	_check("sul, solo e munição", main.player.position.z > 55 and not main.squad and main.player.weapon.reserve == 150)
	await _use(main.player.position)
	_check("caminhão utilizável", main.player.vehicle is PatrolVehicle and main.player.vehicle.kind == PatrolVehicle.Kind.TRUCK)
	if main.player.vehicle:
		main.player.leave()
	var desert: DesertMission = main.mission
	desert._on_signal()
	desert._on_landed()
	desert._on_board()
	_check("extração solo", main.player.seat != null)
	main._to_base()
	await _load()
	await _pilot_trip()
	for i in range(5):
		base = main.mission
		base.open_map()
		main.hud.panel.mission_chosen.emit(i, i == 4)
		if i == 0:
			main.hud.panel._pilot.button_pressed = true
		main.hud.panel.confirmed.emit()
		var at := base._boarding.pos - Vector3.UP
		if i <= 2:
			at.x += 2.8
		await _use(at, true)
		await _wait(0.35)
		if i == 0:
			await _tap("interact")
		elif i >= 3:
			await _wait(2.6)
			await _photo("transporte_%d" % i)
		await _load()
		_check("destino %d" % i, Game.mission == i and Game.night == (i == 4) and not get_tree().paused and not main.trip)
		if i == 0:
			_check("pular a viagem preserva os aliados", main.squad.members.size() == 3 and not Game.arrival)
			main._restart()
			await _load()
			_check("reinício direto", not main.trip and main.player.is_on_floor())
		main._to_base()
		await _load()
		_check("abortar volta direto à ilha", not main.trip)
	main._choose(0)
	await _load()
	_check("atalho mantém equipe e munição originais", main.squad.members.size() == 3 and main.player.weapon.reserve == 120)
	for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for sound in get_tree().root.find_children("*", kind, true, false):
			sound.stop()
	get_tree().paused = true
	for i in 6:
		OS.delay_msec(20)
		await get_tree().process_frame
	print("RESULTADO: ", failures)
	get_tree().quit(failures)


func _pilot_trip() -> void:
	var base: BaseMission = main.mission
	base.open_map()
	main.hud.panel.mission_chosen.emit(0, false)
	var planner := main.hud.panel as BaseMission.Planner
	planner._pilot.button_pressed = true
	_press("Navio e caminhão  ·  Sul")
	_check("caminhão desativa pilotagem", not planner.draft.pilot and not planner._pilot.visible)
	_press("Helicóptero  ·  Oeste")
	planner._pilot.button_pressed = true
	await _photo("piloto")
	planner.confirmed.emit()
	_check("plano preserva pilotagem", base.plan.copy().pilot)
	await _use(base._boarding.pos + Vector3(2.7, -1, 0), true)
	Input.action_press("move_forward")
	await _wait(0.4)
	_check("sem avanço no solo", main.trip.flight.offset == Vector3.ZERO)
	Input.action_press("jump")
	await _wait(2.6)
	Input.action_release("jump")
	_check("decola sem pular a viagem", main.trip.flight.offset.y > 24 and main.trip.flight.offset.z < 0)
	await _photo("decolagem")
	await _load()
	Input.action_release("move_forward")
	_check("aproximação manual", main.trip.flight != null and main._time == 0)
	await _tap("camera")
	Input.action_press("move_right")
	await _wait(0.6)
	Input.action_release("move_right")
	main._pause()
	var before: Vector3 = main.trip.flight.offset
	await _wait(0.3)
	_check("pausa congela a pilotagem", before == main.trip.flight.offset and before.x > 4)
	main._resume()
	await _photo("vertical")
	await _tap("camera")
	Input.action_press("move_left")
	await _wait(1.2)
	Input.action_release("move_left")
	await _wait(0.8)
	_check("corrige o desvio lateral", absf(main.trip.flight.offset.x) < 4)
	Input.action_press("move_forward")
	await _wait(6.5)
	Input.action_release("move_forward")
	_check("aguarda descida sobre a zona", main.trip.flight.distance <= 4 and main._time == 0)
	Input.action_press("crouch")
	await _wait(2.3)
	await _tap("camera")
	await _photo("pouso")
	await _disembark()
	Input.action_release("crouch")
	_check("desembarque manual a oeste com equipe", main.player.position.x < -45 and main.squad.members.size() == 3)
	main._to_base()
	await _load()
	base = main.mission
	base.open_map()
	main.hud.panel.mission_chosen.emit(0, true)
	main.hud.panel._pilot.button_pressed = true
	main.hud.panel.confirmed.emit()
	await _use(base._boarding.pos + Vector3(2.7, -1, 0), true)
	Input.action_press("jump")
	Input.action_press("move_forward")
	await _load()
	Input.action_release("jump")
	Input.action_release("move_forward")
	Input.action_press("crouch")
	await _wait(4.0)
	Input.action_release("crouch")
	_check("não pousa fora da zona", main.trip.flight.offset.y >= 8 and main._time == 0)
	await _tap("interact")
	await _disembark()
	_check("pular a aproximação manual mantém o destino", Game.night and main.player.position.x < -45)
	main._to_base()
	await _load()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _tap(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await get_tree().process_frame


func _disembark() -> void:
	while main.trip:
		await get_tree().process_frame
	await _wait(0.2)
	_check("controle devolvido ao jogador", main.player.camera.is_current() and main.player.can_process() and not main.hud.in_transit)


func _load() -> void:
	if not get_tree().current_scene or get_tree().current_scene == main:
		await get_tree().scene_changed
	main = get_tree().current_scene
	while not main.ready_to_play:
		await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout


func _use(at: Vector3, boarding := false) -> void:
	main.player.global_position = at + Vector3.UP * 0.05
	main.player.reset_physics_interpolation()
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_press("interact")
	await get_tree().physics_frame
	if boarding:
		for i in 50:
			await get_tree().physics_frame
			if not is_instance_valid(main) or main.mission._departing:
				break
		_check("embarque", not is_instance_valid(main) or main.mission._departing)
	Input.action_release("interact")
	if not boarding:
		await get_tree().physics_frame
		await get_tree().physics_frame


func _press(title: String) -> void:
	for b in main.hud.panel.find_children("*", "Button", true, false):
		if b.text == title:
			b.button_pressed = true
			b.pressed.emit()
			return
	_check(title, false)


func _check(what: String, ok: bool) -> void:
	print("[ok] " if ok else "[FALHA] ", what)
	if not ok:
		failures += 1


func _photo(file: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/out/ilha_%s.png" % file)
