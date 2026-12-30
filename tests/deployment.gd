extends Node
## godot --headless --path . res://tests/deployment.tscn -- --test
## O controlador sobrevive às trocas de cena para exercitar o embarque real.

var main: Node
var failures := 0
var elapsed := 0.0


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed > 220.0:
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
		main.hud.panel.mission_chosen.emit(i, MissionList.ALL[i].get("night_only", false))
		await get_tree().process_frame
		await get_tree().process_frame
		var panel := main.hud.panel as BaseMission.Planner
		var bounds: Rect2 = panel.get_child(0).get_global_rect()
		_check("planejamento cabe na tela %d" % i, bounds.end.y <= panel.size.y and bounds.end.x <= panel.size.x)
		panel.back.emit()
	main.hud.panel.mission_chosen.emit(0, true)
	var planner := main.hud.panel as BaseMission.Planner
	_press("Ninguém", 2)
	_press("Ninguém", 0)
	_press("Luz  ·  Nv. 1")
	_press("+2 granadas")
	_press("Escopeta")
	_press("Equipar esquadrão")
	_press("Luneta")
	_press("Vaz  ·  Nv. 1")
	_press("Colete")
	_press("Luz  ·  Nv. 1")
	_check("a carga segue o nome no rascunho", planner.draft.gear_for(1) == "luneta" and planner.draft.gear.vaz == "colete" and Progress.roster.gear.luz == "leve")
	_press("Arma e deslocamento")
	await _photo("plano")
	planner._confirm.pressed.emit()
	_check("confirmar salva só o escalado", Progress.roster.gear.luz == "luneta" and Progress.roster.gear.vaz == "leve" and base.plan.gear.vaz == "leve")
	_check("só atirador no heliponto", base.world.island.team.get_child_count() == 1 and base.plan.roles == [1])
	base.open_map()
	main.hud.panel.mission_chosen.emit(0, false)
	main.hud.panel._route(1)
	_press("Equipar esquadrão")
	_press("Curativo")
	_press("Vaz  ·  Nv. 1")
	main.hud.panel.closed.emit()
	_check("cancelar preserva a carga", base.plan.gear_for(1) == "luneta" and Progress.roster.gear.luz == "luneta")
	_check("cancelar preserva o plano", base.plan.night and base.plan.route == Game.Plan.Route.HELI and base.plan.soldiers == ["", "luz", ""])
	await _photo("partida")
	await _use(base._boarding.pos + Vector3(2.7, -1, 0), true)
	await _wait(2.3)
	_check("voo com o atirador", main.trip._airframe.passengers.size() == 2)
	await _photo("voo")
	await _tap("camera")
	_check("câmera de passageiro", main.trip.alternate and main.player.at_door() and not main.trip._passenger.visible)
	_check("arma do plano na porta", main.player.weapon.gun.shell_by_shell and main.player.weapon.is_visible_in_tree())
	await _photo("cabine")
	await _tap("fire")
	_check("disparo na partida", main.player.weapon.shots == 1)
	main._pause()
	var before: float = main.trip.elapsed
	await _wait(0.25)
	_check("pausa congela o voo", main.trip.elapsed == before)
	main._resume()
	_check("retoma a bordo", main.player.camera.is_current() and main.player.at_door())
	await _wait(3.5)
	await _tap("fire")
	_check("sem tiros no mapa da viagem", main.trip._camera.is_current() and main.player.weapon.shots == 1)
	await _photo("rota")
	await _load()
	await _wait(2.2)
	_check("chegada sem combate e sem contar tempo", main.trip != null and main._time == 0 and not main.enemies[0].is_physics_processing())
	await _photo("aproximacao")
	var rounds: int = main.player.weapon.ammo
	await _tap("fire")
	_check("primeiro tiro na aproximação libera os guardas", main.player.at_door() and main.enemies[0].is_physics_processing())
	_check("esquadrão protegido até o pouso", not main.squad.can_process() and not main.squad.members[0].is_in_group("squad"))
	await _disembark()
	_check("desembarca com a munição restante", main.player.weapon.ammo == rounds - 1 and not main.player.seat and main.player.is_on_floor())
	_check("aliado volta ao combate", main.squad.can_process() and main.squad.members[0].is_in_group("squad"))
	_check("oeste à noite", Game.night and main.player.position.x < -100)
	_check("esquadrão parcial", main.squad.members.size() == 1 and main.squad.members[0].role == SquadMember.Role.SNIPER)
	_check("identidade no destino", main.squad.members[0].title() == "Luz · Atirador")
	_check("luneta na chegada", main.squad.members[0].reach() == 160.0)
	await _photo("equipe")
	_check("kit de granadas", main.player.weapon.grenades == 5)
	_check("escopeta equipada", main.player.weapon.gun.shell_by_shell)
	main.player.pitch = -1.2
	await get_tree().process_frame
	main.squad._mark()
	_check("sem especialista", main.squad.target == null)
	main._finish(true)
	main._finish(true)
	await _wait(0.8)
	var records := Progress.roster.records
	_check("vitória paga uma só vez ao atirador escolhido", records.luz.xp == 100 and records.luz.missions == 1 and records.vaz.xp == 0 and Progress.stats.won == 1)
	_check("promoção no resultado", main.hud.screen._report.squad[0].promoted and main.hud.screen.tall() <= 900)
	await _photo("resultado")
	main._to_base()
	await _load()
	_check("retorno leva os sobreviventes", main.trip != null and main.trip._airframe.passengers.size() == 2)
	await _wait(3.2)
	await _photo("retorno")
	await _disembark()
	_check("desembarca no heliponto", main.player.position.distance_to(BaseWorld.Island.ORIGIN + BaseWorld.Island.PAD) < 4)
	base = main.mission
	_check("retorno", Game.operation == null and base.place == "Ilha" and not Game.night)
	_check("retorno não repete a recompensa", records.luz.xp == 100 and Progress.stats.won == 1)
	base.open_records()
	_press("Esquadrão")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("ficha no alojamento", main.hud.panel.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Tiago Luz"))
	_check("carga no alojamento", main.hud.panel.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Carga  ·  Luneta"))
	await _photo("alojamento")
	main.hud.panel.closed.emit()
	base.open_map()
	main.hud.panel.mission_chosen.emit(0, false)
	planner = main.hud.panel
	for role in 3:
		_press("Ninguém", role)
	_press("Equipar esquadrão")
	_check("solo sem itens aliados", planner._equipment.find_children("*", "Button", true, false).is_empty())
	_press("Arma e deslocamento")
	_press("Navio e veículo  ·  Sul")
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
	_check("pular chegada estaciona o caminhão", not main.trip and is_equal_approx(main.mission.transport.position.z, DesertWorld.SOUTH_STOP.y))
	_check("sul, solo e munição", main.player.position.z > 115 and not main.squad and main.player.weapon.reserve == 150)
	await _use(main.player.position)
	_check("caminhão utilizável", main.player.vehicle is PatrolVehicle and main.player.vehicle.kind == PatrolVehicle.Kind.TRUCK)
	if main.player.vehicle:
		main.player.leave()
	var desert: DesertMission = main.mission
	desert._on_signal()
	desert._on_landed()
	desert._on_board()
	_check("extração solo", main.player.seat != null)
	var before_solo := records.duplicate(true)
	main._finish(true)
	await _wait(0.8)
	_check("vitória solo não treina a reserva", records == before_solo)
	main._to_base()
	await _load()
	await _disembark()
	await _pilot_trip()
	await _road_trips()
	for i in MissionList.ALL.size():
		base = main.mission
		base.open_map()
		main.hud.panel.mission_chosen.emit(i, MissionList.ALL[i].get("night_only", false))
		if i == 0:
			main.hud.panel._pilot.button_pressed = true
		if i == 1:
			_press("Luz  ·  Nv. 2")
			_press("Melo  ·  Nv. 1")
			_press("Ninguém", 0)
		main.hud.panel.confirmed.emit()
		var at := base._boarding.pos - Vector3.UP
		if i <= 2 or i == 5:
			at.x += 2.8
		await _use(at, true)
		await _wait(0.35)
		if i == 0:
			await _tap("interact")
		elif i >= 3:
			await _wait(2.6)
			await _photo("transporte_%d" % i)
		await _load()
		_check("destino %d" % i, Game.mission == i and Game.night == MissionList.ALL[i].get("night_only", false) and not get_tree().paused and not main.trip)
		if i == 6:
			_check("lancha para a ilha em quarentena", Game.operation.route == Game.Plan.Route.PORT and main.mission is QuarantineMission and main.squad.members.size() == 3)
		if i == 5:
			_check("caminhão para a Cidade", Game.operation.route == Game.Plan.Route.FERRY and main.mission is CityMission and main.squad.members.size() == 3)
		if i == 0:
			_check("pular a viagem preserva os aliados", main.squad.members.size() == 3 and not Game.arrival)
			main._restart()
			await _load()
			_check("reinício direto", not main.trip and main.player.is_on_floor())
		if i == 1:
			_check("Planície recebe o veterano e o ferido recuperado", main.squad.members.size() == 2 and main.squad.members[0].level == 2
				and main.squad.members[1].soldier_id == "melo" and main.squad.members[1].health == 100)
			_check("a dupla mantém a carga do Deserto", main.squad.members[0].gear == "luneta" and main.squad.members[1].gear == "suporte")
			main._finish(false)
			await _wait(2.0)
			_check("derrota registra a tentativa sem pagar", records.luz.missions == 2 and records.luz.xp == 100 and records.melo.xp == 75)
			main._restart()
			await _load()
			_check("recomeço preserva a dupla sem repetir o resultado", main.squad.members[0].soldier_id == "luz" and records.luz.missions == 2)
			main._finish(true)
			await _wait(0.8)
			_check("nova vitória na Planície", records.luz.xp == 200 and records.melo.xp == 175)
		main._to_base()
		await _load()
		_check("abortar volta direto à ilha", not main.trip)
	main._choose(0)
	await _load()
	_check("atalho mantém equipe e munição originais", main.squad.members.size() == 3 and main.player.weapon.reserve == 120)
	main._finish(true)
	await _wait(0.8)
	_check("cartão treina só os três padrão", records.lima.xp == 100 and records.vaz.xp == 100 and records.cruz.xp == 100 and records.luz.xp == 200)
	for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for sound in get_tree().root.find_children("*", kind, true, false):
			sound.stop()
	get_tree().paused = true
	for i in 6:
		OS.delay_msec(20)
		await get_tree().process_frame
	print("RESULTADO: ", failures)
	get_tree().quit(failures)


func _road_trips() -> void:
	for kind in Game.Plan.VEHICLES:
		var base: BaseMission = main.mission
		base.open_map()
		main.hud.panel.mission_chosen.emit(0, kind == PatrolVehicle.Kind.JEEP)
		var planner := main.hud.panel as BaseMission.Planner
		_press("Navio e veículo  ·  Sul")
		_press(PatrolVehicle.LABELS[kind])
		planner._driver.button_pressed = true
		if kind == PatrolVehicle.Kind.APC:
			_press("+2 granadas")
			_press("Reis  ·  Nv. 1")
			_press("Ninguém", 1)
			_press("Melo  ·  Nv. 1")
			_press("Equipar esquadrão")
			_press("Curativo")
			_press("Porta-foguetes")
			_press("Arma e deslocamento")
			await _photo("garagem")
		await get_tree().process_frame
		await get_tree().process_frame
		var bounds: Rect2 = planner.get_child(0).get_global_rect()
		_check("plano do veículo cabe na tela", bounds.end.y <= planner.size.y and bounds.end.x <= planner.size.x)
		planner.confirmed.emit()
		var vehicle := base.world.island.garage[kind]
		_check("marcador na vaga de " + PatrolVehicle.LABELS[kind], base._boarding.pos.is_equal_approx(vehicle.global_position + Vector3.UP))
		base.open_map()
		main.hud.panel.mission_chosen.emit(0, false)
		_press("Helicóptero  ·  Oeste")
		_check("rota aérea desativa motorista", not main.hud.panel.draft.drive and not main.hud.panel._driver.visible)
		main.hud.panel.closed.emit()
		_check("cancelar preserva o veículo e o motorista", base.plan.drive and base.plan.vehicle == kind)
		await _use(base._boarding.pos + Vector3(0, -1, -3.8), true)
		await _wait(0.5)
		_check("navio leva o veículo escolhido", vehicle.get_parent() == main.trip._craft)
		if kind == PatrolVehicle.Kind.APC:
			await _wait(1.8)
			await _photo("navio_blindado")
		else:
			await _tap("jump")
		await _load()
		var v: PatrolVehicle = main.mission.transport
		_check("chegada ao volante de " + v.hull_name, main.player.vehicle == v and v.kind == kind and not main.trip and not Game.arrival)
		_check("controle e cronômetro ativos", main._time > 0 and main.enemies[0].can_process() and main.player.camera.is_current())
		if kind == PatrolVehicle.Kind.JEEP:
			_check("jipe armado com equipe a pé", Game.night and v.armed and v._passengers.is_empty() and main.squad.members[0].visible)
		else:
			_check("equipe selecionada a bordo", v._passengers.size() == (2 if kind == PatrolVehicle.Kind.APC else 3))
		main._pause()
		_check("pausa mostra os comandos do veículo", "dirigir" in main.hud.screen._keys_text and ("metralhadora" in main.hud.screen._keys_text) == v.armed)
		main._resume()
		var start := v.position
		Input.action_press("move_forward")
		await _wait(2.1)
		Input.action_release("move_forward")
		_check("passa pela caixa de munição sem travar", v.position.z < start.z - 16 and v.velocity.length() > 8)
		if kind == PatrolVehicle.Kind.APC:
			_check("blindado equipado e carga preservada", v.bulletproof and v.armed and main.player.weapon.grenades == 5)
			await _photo("blindado")
		await _use(main.player.position)
		_check("saída com a equipe", not main.player.vehicle and v._passengers.is_empty() and main.squad.members[0].visible)
		if kind == PatrolVehicle.Kind.TRUCK:
			main.player.enter(v)
			main._finish(false)
			await _wait(2.0)
			_check("o resultado inclui passageiros fora do grupo de física", v._passengers.size() == 3
				and main.hud.screen._report.squad.size() == 3 and Progress.roster.records.lima.missions == 1 and Progress.roster.records.lima.xp == 0)
		if kind == PatrolVehicle.Kind.APC:
			main.squad.members[0].take_damage(60)
			_check("Reis usou o curativo após desembarcar", main.squad.members[0].dressing_used and main.squad.members[0].health == 75)
			main._restart()
			await _load()
			_check("reinício ao volante sem travessia", not main.trip and main.player.vehicle.kind == kind and main.player.vehicle._passengers.size() == 2)
			var seated: Array = main.player.vehicle._passengers
			_check("reinício não troca passageiros nem paga", seated[0].soldier_id == "reis" and seated[1].soldier_id == "melo" and Progress.roster.records.reis.missions == 0)
			_check("reinício repõe o curativo sem trocar o equipamento", seated[0].gear == "curativo" and not seated[0].dressing_used and seated[1].gear == "suporte")
			main.player.leave()
			main.squad.members[1].take_damage(100)
			main.mission._on_signal()
			main.mission._on_landed()
			main.mission._on_board()
			_check("só Reis embarca na extração", main.mission.helicopter._model.passengers.size() == 1)
			main._finish(true)
			await _wait(0.8)
			_check("bônus só para o sobrevivente", Progress.roster.records.reis.xp == 100 and Progress.roster.records.melo.xp == 75 and Progress.roster.records.melo.down == 1)
		main._to_base()
		if kind == PatrolVehicle.Kind.APC:
			_check("manifesto de volta preserva a identidade e a carga", Game.arrival.soldiers == ["reis", "", ""] and Game.arrival.gear_for(0) == "curativo")
		await _load()
		if kind == PatrolVehicle.Kind.APC:
			await _disembark()
	# Como passageiro, o jipe percorre o trecho final sem cobrar tempo da missão.
	var home: BaseMission = main.mission
	home.open_map()
	main.hud.panel.mission_chosen.emit(0, false)
	_press("Navio e veículo  ·  Sul")
	_press("Jipe")
	main.hud.panel.confirmed.emit()
	await _use(home._boarding.pos + Vector3(0, -1, -3.8), true)
	await _load()
	_check("passageiro acompanha a chegada do jipe", main.trip != null and main._time == 0 and main.mission.transport.kind == PatrolVehicle.Kind.JEEP)
	await _disembark()
	_check("jipe disponível após o desembarque", main.player.vehicle == null and main.mission.transport.position.z == DesertWorld.SOUTH_STOP.y)
	await _use(main.player.position)
	_check("assume o jipe estacionado", main.player.vehicle == main.mission.transport)
	main._to_base()
	await _load()


func _pilot_trip() -> void:
	var base: BaseMission = main.mission
	base.open_map()
	main.hud.panel.mission_chosen.emit(0, false)
	var planner := main.hud.panel as BaseMission.Planner
	planner._pilot.button_pressed = true
	_press("Navio e veículo  ·  Sul")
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
	await _tap("aim")
	_check("piloto pode mirar pela porta", main.player.at_door() and main.player.camera.is_current())
	await _tap("fire")
	_check("piloto dispara sem pular o pouso", main.player.weapon.shots == 1 and main.trip.flight != null)
	await _tap("camera")
	_check("retoma a câmera de pilotagem", not main.player.at_door() and main.trip._camera.is_current())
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
	_check("desembarque manual a oeste com equipe", main.player.position.x < -100 and main.squad.members.size() == 3)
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
	Input.action_press("fire")
	await _wait(0.3)
	var shots: int = main.player.weapon.shots
	_check("rajada na aproximação", shots > 1)
	await _tap("interact")
	await _disembark()
	Input.action_release("fire")
	_check("pular não prolonga a rajada no chão", main.player.weapon.shots == shots)
	_check("pular a aproximação manual mantém o destino", Game.night and main.player.position.x < -100)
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


func _press(title: String, occurrence := 0) -> void:
	for b in main.hud.panel.find_children("*", "Button", true, false):
		if b.text == title:
			if occurrence > 0:
				occurrence -= 1
				continue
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
