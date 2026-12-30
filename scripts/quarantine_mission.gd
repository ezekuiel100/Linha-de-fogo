class_name QuarantineMission
extends Mission
## O estado da ilha pertence à tentativa. Baixas, mutações e o desvio da
## sirene não passam para a próxima partida.
const Island := preload("res://scripts/quarantine_world.gd")
const Flight := preload("res://scripts/quarantine_flight.gd")
const Form := Infected.Stage
const DEFENSE := 120.0
const MAX_ACTIVE := 44
const SCREAM_RADIUS := 22.0
const SCREAM_TARGETS := 3
const WAVES := [120, 105, 90, 75, 60, 45, 30, 18, 9]
enum Phase { EXPLORE, ESCAPE, DEFEND, BOARD }
var phase := Phase.EXPLORE
var island: Island
var truck: PatrolVehicle
var turret: Emplacement
var zero: PatientZero
var airframe: Airframe
var flight: Flight
var power := false
var card := false
var connected := false
var siren_used := false
var siren_left := 0.0
var patient_dead := false
var remaining := DEFENSE
var wave := 0
var infection := 0
var _exposure := {}
var _kits: Array[Interactable] = []
var _clinic: Infected
var _cinema: Array[Infected] = []
var _dark := false
var _refresh_in := 0.0
var _card: Interactable
var _power: Interactable
var _relay: Interactable
var _sample: Interactable
var _radio: Interactable
var _horn: Interactable
var _board: Interactable
var _scream_left := 0.0
var _chase_in := 10.0
var _first_turn := false
var _air_sound: AudioStreamPlayer3D


func _begin() -> void:
	island = main.world
	Sfx.prepare_quarantine()
	island.bell.rang.connect(_ring_bell)
	truck = PatrolVehicle.new()
	truck.kind = PatrolVehicle.Kind.TRUCK
	truck.world = island
	truck.position = Island.GARAGE
	truck.rotation.y = PI
	main.add_armor(truck)
	turret = Emplacement.new()
	turret.world = island
	turret.position = Island.PAD + Vector3(-1, 0, -10)
	main.add_armor(turret)
	_card = _add(Island.CARD, 2.3, "pegar cartão", 0.5, _get_card)
	_power = _add(Island.SWITCH, 2.4, "ligar gerador", 1.3, _start_power)
	_relay = _add(Island.RELAY, 2, "religar sirene do farol", 0.9, _connect_horn)
	_relay.enabled = false
	_sample = _add(Island.SAMPLE, 2.3, "retirar amostra", 1.1, _release)
	_sample.blocked = _locked
	_radio = _add(Island.RADIO, 2.6, "chamar helicóptero", 1.0, _defend)
	_radio.enabled = false
	_horn = _add(Island.RADIO, 2.6, "acionar sirene do farol", 0.35, _siren)
	_horn.enabled = false
	_board = _add(Island.PAD + Vector3.UP, 3.6, "embarcar com a amostra", 0.45, _extract)
	_board.enabled = false
	for p: Vector3 in [Island.CLINIC + Vector3(4, 0, -3), Island.POWER + Vector3(-4, 0, 2), Island.PAD + Vector3(8, 0, 3)]:
		var med := Kit.box(island, Vector3(0.74, 0.45, 0.54), p + Vector3.UP * 0.35, Color("197d60"))
		for size: Vector3 in [Vector3(0.32, 0.07, 0.02), Vector3(0.07, 0.32, 0.02)]:
			Kit.box(med, size, Vector3(0, 0, 0.28), Color.WHITE).material_override = Kit.mat(Color.WHITE, 1.5)
		var kit := _add(med.position, 2.1, "tratar infecção da equipe", 0.55, Callable())
		_kits.append(kit)
		kit.used.connect(_treat.bind(kit, med))
		kit.blocked = _healthy
	_populate()
	_after(4.0, _harbor_signal)
	_refresh()


func _harbor_signal() -> void:
	if main.finished or phase != Phase.EXPLORE or _player.position.distance_to(Island.PORT) > 35:
		return
	Sfx.play("zm_siren", -16, 0, 0.72)
	for e: Infected in main.enemies:
		if e.position.distance_to(Island.PORT) < 42:
			e.divert(Island.TOWER, 4)
	_hud.banner("A sirene atraiu os infectados. Procure o painel junto ao gerador.")


func _populate() -> void:
	for p: Vector3 in [Vector3(-60, 0, 52), Vector3(-50, 0, 26), Vector3(-36, 0, 17), Vector3(-72, 0, 5),
			Vector3(-25, 0, -6), Vector3(-41, 0, -18), Vector3(-83, 0, -18), Vector3(-17, 0, 33)]:
		_spawn(Form.WALKER, p)
	_clinic = _spawn(Form.WALKER, Island.CLINIC)
	_clinic.stationary = true
	for p: Vector3 in [Vector3(-35, 0, -36), Vector3(-21, 0, -43), Vector3(15, 0, -13), Vector3(50, 0, -59), Vector3(3, 0, 30)]:
		_spawn(Form.RUNNER, p)
	for i in 6:
		var e := _spawn(Form.WALKER, Island.CINEMA + Vector3(3.1 + (i % 3) * 1.2, 0, -1.4 + floori(i / 3.0) * 1.8))
		e.stationary = true
		e.set_physics_process(false)
		e.body.pose(0, Form.WALKER, 0, 0, 0.92, 0)
		_cinema.append(e)
	_spawn(Form.SCREAMER, Vector3(16, 0, -51))
	_spawn(Form.SOLDIER, Vector3(37, 0, -66))
	_spawn(Form.BRUTE, Vector3(60, 0, -53))
	_spawn(Form.CRAWLER, Vector3(9, 0, 18))
	_spawn(Form.CRAWLER, Vector3(15, 0, 32))


func _spawn(stage: Infected.Stage, at: Vector3, hunting := false) -> Infected:
	var e := Infected.new(stage)
	e.hunter = hunting
	e.position = NavigationServer3D.map_get_closest_point(island.get_world_3d().navigation_map, at)
	e.bitten.connect(_bite)
	e.screamed.connect(_scream)
	main.add_enemy(e)
	if siren_left > 0 and e.position.x < 43:
		e.divert(Island.TOWER, siren_left)
	return e


func _get_card() -> void:
	card = true
	island.card_model.hide()
	_card.enabled = false
	_advance("Cartão recolhido")


func _start_power() -> void:
	power = true
	island.power_light.show()
	_power.enabled = false
	_relay.enabled = true
	get_tree().call_group("enemies", "hear", Island.POWER, 42.0)
	_advance("Gerador ligado. O painel ao lado alimenta a sirene.")


func _connect_horn() -> void:
	_relay.enabled = false
	connected = true
	_horn.enabled = phase == Phase.DEFEND
	_advance("Sirene disponível no rádio durante a defesa")


func _locked() -> String:
	if not power or not card:
		return "Falta o gerador" if card else "Falta o cartão" if power else "Faltam cartão e energia"
	return ""


func _advance(text: String) -> void:
	Sfx.play("done", -5)
	_hud.banner(text)
	objective_done.emit()
	_refresh()


func _release() -> void:
	if phase != Phase.EXPLORE or not card or not power:
		return
	phase = Phase.ESCAPE
	alarmed = true
	_sample.enabled = false
	_radio.enabled = true
	island.sample_model.hide()
	island.lab_lights.show()
	_wake_cinema()
	Sfx.play("zm_siren", -7, 0, 1.18)
	zero = PatientZero.new()
	zero.position = Island.LAB + Vector3(0, 0, -14)
	zero.ambush.connect(_tree_falls)
	zero.changed.connect(_hud.banner)
	zero.bitten.connect(_bite)
	main.add_enemy(zero)
	for e: Infected in main.enemies:
		e.hunter = true
		if e.stage == Form.WALKER and e.global_position.distance_to(Island.CINEMA) < 12:
			e.mutate()
	for i in 6:
		_spawn(Form.RUNNER if i % 3 == 0 else Form.WALKER, Vector3(30 + i * 4, 0, -48), true)
	_advance("Contenção rompida! Fuja pela mata ou pegue o caminhão.")


func _tree_falls() -> void:
	_hud.banner("Árvore na estrada! Desvie pelo acostamento ou saia a pé.")
	Sfx.play_at("crack", PatientZero.ROAD_CUT, 6)
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(island.road_tree, "rotation:z", -1.52, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		# O tronco impede o caminhão. A infantaria passa por cima.
		var log_body := Kit.body(island, PatientZero.ROAD_CUT)
		log_body.collision_layer = Game.LAYER_SOLID
		var shape := BoxShape3D.new()
		shape.size = Vector3(10, 1.3, 1.2)
		Kit.collider(log_body, shape, Vector3(5, 0.65, 0))
		Sfx.play_at("zm_stomp", PatientZero.ROAD_CUT, 7))


func _scream(source: Infected) -> void:
	if main.finished or settled or _scream_left > 0:
		return
	_scream_left = 10
	# Cada mutação ocupa o lugar de um reforço. A sirene mantém a prioridade.
	var nearby: Array[Infected] = []
	var origin := source.global_position
	for e: Infected in main.enemies:
		if e.stage != Form.WALKER or e.turning > 0 or e.lure_left > 0 or e.stationary:
			continue
		if origin.distance_to(e.global_position) <= SCREAM_RADIUS:
			nearby.append(e)
	nearby.sort_custom(func(a: Infected, b: Infected) -> bool:
		return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position))
	var count := mini(SCREAM_TARGETS, nearby.size())
	for i in count:
		nearby[i].mutate()
	_reinforce(SCREAM_TARGETS - count, Form.RUNNER)
	if count > 0:
		_hud.banner("O grito provoca mutações! Mire na cabeça.")
	else:
		_hud.banner("Gritador! Os infectados ouviram o chamado.")


func _reinforce(count: int, form: Infected.Stage) -> void:
	var directions: Array = Island.APPROACHES
	if phase == Phase.EXPLORE:
		directions = [Island.CINEMA, Island.GARAGE, Island.STATION]
	elif phase == Phase.ESCAPE:
		directions = [Island.CINEMA, Island.GARAGE, Island.APPROACHES[1], Island.APPROACHES[2]]
	for i in count:
		if main.enemies.size() >= MAX_ACTIVE:
			break
		var p: Vector3 = directions[(wave + i) % directions.size()]
		p += Vector3(randf_range(-4, 4), 0, randf_range(-3, 3))
		if p.distance_to(_player.global_position) < 15:
			continue
		_spawn(form if i % 3 == 0 else Form.WALKER, p, true)


func _defend() -> void:
	if phase != Phase.ESCAPE:
		return
	phase = Phase.DEFEND
	_radio.enabled = false
	_horn.enabled = connected
	if is_instance_valid(zero) and zero.is_alive():
		zero.hear(Island.RADIO, INF)
	_advance("Piloto a dois minutos. Defenda a zona de pouso!")


func _ring_bell() -> void:
	if main.finished or settled:
		return
	for e: Infected in main.enemies:
		if e.global_position.distance_to(Island.BELFRY) > CemeteryBell.RADIUS or e.lure_left > 0 or e.stationary:
			continue
		if e is PatientZero:
			e.hear_bell(Island.BELFRY, CemeteryBell.DURATION)
		else:
			e.divert(Island.BELFRY, CemeteryBell.DURATION)
	if is_instance_valid(zero) and zero.is_alive() and zero.fooled_by_bell:
		_hud.banner("Ele já conhece o truque do sino.")
	else:
		_hud.banner("Sino tocando! Passe pela horda.")
	_refresh()


func _siren() -> void:
	if siren_used or not connected or phase != Phase.DEFEND:
		return
	_horn.enabled = false
	siren_used = true
	siren_left = 30
	Sfx.play("zm_siren", -2, 0, 0.72)
	for e: Infected in main.enemies:
		if e.global_position.x < 43:
			e.divert(Island.TOWER, siren_left)
	_hud.banner("Sirene ativa! Cubra a estrada leste.")
	reveal(1)


func _defense(delta: float) -> void:
	remaining = maxf(remaining - delta, 0)
	if wave < WAVES.size() and remaining <= WAVES[wave]:
		var forms := [Form.WALKER, Form.RUNNER, Form.RUNNER, Form.SCREAMER, Form.SOLDIER,
			Form.BRUTE, Form.RUNNER, Form.SOLDIER, Form.RUNNER]
		_reinforce(7 if wave < 4 else 9, forms[wave])
		wave += 1
	if remaining <= 20 and not airframe:
		airframe = Airframe.new()
		airframe.position = Island.PAD + Vector3(0, 38, 116)
		island.add_child(airframe)
		_air_sound = AudioStreamPlayer3D.new()
		_air_sound.stream = Sfx.stream("rotor")
		_air_sound.bus = Settings.EFFECTS
		_air_sound.unit_size = 12
		_air_sound.max_db = -6
		airframe.add_child(_air_sound)
		_air_sound.play()
		_hud.banner("Resgate à vista! Reúna o esquadrão.")
	if airframe:
		var f := remaining / 20.0
		airframe.position = Island.PAD + Vector3(0, 0.1 + 38 * f, 116 * f * f)
		airframe.wash(0)
	if remaining <= 0:
		phase = Phase.BOARD
		_board.enabled = true
		_horn.enabled = false
		_advance("Helicóptero no chão! Embarque com a amostra.")


func _extract() -> void:
	if phase != Phase.BOARD or settled or main.finished:
		return
	settled = true
	_board.enabled = false
	_player.safe = true
	for e: Infected in main.enemies:
		e.set_physics_process(false)
	# O primeiro lugar da direita fica em foco na decolagem. Quem já caiu
	# não embarca, mesmo que ainda tenha uma entrada na tabela de exposição.
	var survivors: Array[SquadMember] = []
	if main.squad:
		main.squad.stand_down()
		for ally: SquadMember in main.squad.members:
			if ally.health > 0:
				survivors.append(ally)
	survivors.sort_custom(func(a: SquadMember, b: SquadMember) -> bool:
		return _exposure.get(a, 0) > _exposure.get(b, 0))
	for ally in survivors:
		var body := SoldierBody.ally(SquadMember.KINDS[ally.role])
		body.equip_squad(ally.gear, ally.role == SquadMember.Role.MEDIC)
		airframe.take_aboard(body, 1)
	var sick := ""
	if not survivors.is_empty() and _exposure.get(survivors[0], 0) > 0:
		sick = Progress.Roster.surname(survivors[0].soldier_id)
	var seat := Node3D.new()
	seat.position = Flight.EYE
	airframe.add_child(seat)
	_player.board(seat)
	_hud.markers.clear()
	if _hud.night_vision_on():
		_hud.toggle_night_vision()
	_hud.in_transit = true
	_hud.hide_menu()
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	flight = Flight.new()
	layer.add_child(flight)
	flight.done.connect(_end_flight, CONNECT_ONE_SHOT)
	flight.begin(airframe, _air_sound, island.sample_model, sick, infection > 0)


func _end_flight() -> void:
	_hud.in_transit = false
	completed.emit()


func enemy_down(e: Enemy, _called: bool) -> void:
	if e is PatientZero:
		patient_dead = true
		_hud.banner("Paciente Zero abatido. Conclua a extração.")
		reveal(0)


func victory_text() -> String:
	return "Amostra recuperada. Paciente Zero eliminado." if patient_dead else "Amostra recuperada. O Paciente Zero continua na ilha."


func _bite(victim: Node) -> void:
	if main.finished or settled:
		return
	if victim == _player:
		infection = mini(100, infection + 12)
		if infection >= 100:
			_hud.banner("Infecção irreversível")
			failed.emit()
		elif infection >= 60:
			_hud.banner("Infecção alta! Procure uma caixa médica verde.")
	else:
		var who := victim as SquadMember
		_exposure[victim] = _exposure.get(victim, 0) + 20
		if _exposure[victim] >= 100:
			who.take_damage(500)
			who.hide()
			_exposure.erase(who)
			_spawn(Form.SOLDIER, who.global_position, true)
			_hud.banner(Progress.Roster.surname(who.soldier_id)+" se transformou!")
		elif _exposure[victim] == 60:
			_hud.banner(Progress.Roster.surname(who.soldier_id)+" está infectado. Procure uma caixa médica.")


func _healthy() -> String:
	if infection > 0 or _player.health < Player.MAX_HEALTH:
		return ""
	for member: SquadMember in _exposure:
		if member.health > 0:
			return ""
	return "Equipe sem infecção"


func _treat(kit: Interactable, med: MeshInstance3D) -> void:
	infection = maxi(0, infection - 60)
	_player.health = Player.MAX_HEALTH
	_exposure.clear()
	kit.enabled = false
	med.hide()
	_hud.banner("Equipe tratada")
	Sfx.play("done", -5)


func _wake_cinema() -> void:
	if _dark:
		return
	_dark = true
	island.film.hide()
	Sfx.play_at("crack", Island.CINEMA, 3)
	for e in _cinema:
		if is_instance_valid(e) and e.is_alive():
			e.set_physics_process(true)
			e.stationary = false
			e.hear(_player.global_position, INF)


func _physics_process(delta: float) -> void:
	if main.finished:
		return
	if airframe:
		airframe.spin(delta)
	if settled:
		return
	_scream_left -= delta
	siren_left = maxf(0, siren_left - delta)
	_refresh_in -= delta
	if phase == Phase.EXPLORE:
		if not _dark and _player.global_position.distance_to(Island.CINEMA) < 7:
			_wake_cinema()
		if not _first_turn and is_instance_valid(_clinic) and _clinic.is_alive() and _player.global_position.distance_to(Island.CLINIC) < 9:
			_first_turn = true
			_clinic.mutate()
			_hud.banner("Mutação! Acerte a cabeça antes que ele se levante.")
	elif phase == Phase.ESCAPE:
		_chase_in -= delta
		if _chase_in <= 0:
			_chase_in = 14
			_reinforce(4, Form.RUNNER)
	elif phase == Phase.DEFEND:
		_defense(delta)
	if _refresh_in <= 0:
		_refresh()


func _refresh() -> void:
	_refresh_in = 0.2
	var goals: Array[Dictionary] = []
	var marks: Array[Dictionary] = []
	var title := "ILHA DO FAROL   /   02h30"
	if phase == Phase.EXPLORE:
		goals.append({"text": "Cartão da delegacia", "done": card})
		goals.append({"text": "Energia do laboratório", "done": power})
		if not card:
			marks.append({"pos": Island.CARD, "text": "Cartão"})
		if not power:
			marks.append({"pos": Island.SWITCH, "text": "Gerador"})
		elif not connected and _player.global_position.distance_to(Island.RELAY) < 19:
			marks.append({"pos": Island.RELAY, "text": "Sirene opcional", "color": Island.BLUE})
		if card and power:
			goals.append({"text": "Recupere a amostra", "done": false})
			marks.append({"pos": Island.SAMPLE, "text": "Laboratório"})
	elif phase == Phase.ESCAPE:
		title = "FUJA COM A AMOSTRA"
		goals.append({"text": "Chame o resgate pelo rádio", "done": false})
		if not _player.vehicle and truck.alive and _player.global_position.z < -22:
			marks.append({"pos": truck.center() + Vector3.UP * 2, "text": "Caminhão", "color": Island.BLUE})
		marks.append({"pos": Island.RADIO, "text": "Rádio", "color": Island.GREEN})
	elif phase == Phase.DEFEND:
		title = "DEFENDA O HELIPONTO   /   " + Career.clock(ceilf(remaining))
		if _horn.enabled:
			marks.append({"pos": Island.RADIO, "text": "Sirene", "color": Island.BLUE})
		if siren_left > 0:
			goals.append({"text": "Sirene · %d s" % ceili(siren_left), "plain": true})
		if not _player.vehicle and turret.alive:
			marks.append({"pos": turret.center() + Vector3.UP, "text": "Metralhadora", "color": Island.BLUE})
		if not _player.vehicle and _player.weapon.guns[0].reserve < 45:
			marks.append({"pos": Island.PAD + Vector3(8, 1, -3), "text": "Munição", "color": Island.GREEN})
		if _player.global_position.distance_to(Island.PAD) > 20:
			marks.append({"pos": Island.PAD, "text": "Heliponto", "color": Island.GREEN})
	else:
		title = "EMBARQUE COM A AMOSTRA"
		marks.append({"pos": Island.PAD + Vector3.UP, "text": "Embarcar", "color": Island.GREEN})
	var bell := island.bell
	var ringing := bell.cooldown - (CemeteryBell.COOLDOWN - CemeteryBell.DURATION)
	if ringing > 0:
		goals.append({"text": "Sino · %d s" % ceili(ringing), "plain": true})
	elif phase in [Phase.EXPLORE, Phase.ESCAPE] and not _player.vehicle and _player.position.distance_to(Island.BELFRY) < 42:
		var hint := "Sino · atire com a pistola" if bell.cooldown <= 0 else "Sino em %d s" % ceili(bell.cooldown)
		marks.append({"pos": bell.global_position + Vector3.UP, "text": hint, "color": Island.BLUE})
	if is_instance_valid(zero) and zero.is_alive():
		goals.append({"text": "Paciente Zero · %s · %d%%" % [zero.action_text(), ceili(100 * zero.health / Infected.LIFE[Form.ZERO])], "plain": true})
	if infection > 0:
		goals.append({"text": "Infecção · %d%%" % infection, "plain": true})
	var worst := infection
	for member: SquadMember in _exposure:
		if member.health > 0:
			worst = maxi(worst, _exposure[member])
			goals.append({"text": Progress.Roster.surname(member.soldier_id)+" · infecção %d%%" % _exposure[member], "plain": true})
	if worst >= 48:
		var nearest: Interactable
		for kit in _kits:
			if kit.enabled and (not nearest or _player.position.distance_to(kit.pos) < _player.position.distance_to(nearest.pos)):
				nearest = kit
		if nearest:
			marks.append({"pos": nearest.pos, "text": "Tratamento", "color": Island.GREEN})
	_hud.set_objectives(title, goals, 431)
	_hud.markers = marks


class Emplacement extends Vehicle:
	func _ready() -> void:
		team = Team.PLAYER
		max_health = 480
		hull_name = "METRALHADORA"
		entry_action = "usar metralhadora"
		mg_damage = 45
		turn_rate = 4.8
		super()

	func _build() -> void:
		var pole := BoxShape3D.new()
		pole.size = Vector3(0.6, 1.2, 0.6)
		Kit.collider(self, pole, Vector3.UP * 0.6)
		Kit.cylinder(model, 0.14, 0.4, 1.3, Vector3.UP * 0.65, Color("465343"))
		turret.position.y = 1.36
		Kit.box(gun, Vector3(0.4, 0.3, 0.84), Vector3.ZERO, Color("29343c"))
		Kit.box(gun, Vector3(0.34, 0.34, 0.42), Vector3(-0.3, 0, 0), Color("676437"))
		Kit.cylinder(gun, 0.05, 0.07, 1.12, Vector3(0, 0, -0.9), Color("21272a"), Vector3.RIGHT * PI / 2)
		_coax.position = Vector3(0, 0, -1.5)
		gun.add_child(_coax)

	func eye() -> Vector3:
		return super() + Vector3.UP * 0.44

	func control(_driver: Player) -> void:
		machine_gun = Input.is_action_pressed("fire") or Input.is_action_pressed("machine_gun")

	func _physics_process(delta: float) -> void:
		super(delta)
		if machine_gun and not overheated:
			_make_noise(delta, 80)

	func status() -> String:
		return "TRAVADA" if overheated else "Calor %d%%" % int(heat * 100)
