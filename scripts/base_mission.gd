class_name BaseMission
extends Mission
## A vida na base: o que se usa em cada sala, a arma liberada só no campo de treinamento
## e as fichas, o mapa e a bancada, que abrem com o jogo parado.

const PLACES: Array[String] = ["Arsenal", "Sala de operações", "Alojamento", "Hangar", "Campo de treinamento"]
const FIELD := "Campo de instrução"
const GRENADE_REFILL := 2.5
## Abaixo desta altura o jogador já não vê o convés, a não ser perto das aberturas.
const BELOW := 14.5
const Island := BaseWorld.Island
const Plan := preload("res://scripts/operation_plan.gd")
const Planner := preload("res://scripts/operation_panel.gd")
const SHUTTLE := Vector3(14, Carrier.DECK, 33)
const STOPS := [Island.PAD, Island.GARAGE, Island.STRIP, Island.PORT]
var plan: Plan
var _boarding: Interactable
var _departing := false

var world: BaseWorld
var interior: BaseInterior
var training: TrainingRange
var drills := VehicleTraining.new()
## Lugar em que o jogador está.
var place := ""

var _racks: Array[Gun] = []
## Arma emprestada para o treino, ou -1. Não é gravada: sair da base a devolve.
var _lent := -1
var _bench_gun: Gun
var _bench_index := -1
var _showcase := Camera3D.new()
var _focus := Vector3.ZERO
var _from := Vector3.ZERO
var _sway := 0.0
var _show_t := 0.0
var _refill := 0.0
var _challenge: Interactable


func _begin() -> void:
	world = main.world
	interior = world.interior
	training = interior.training
	world.lift.player = _player
	_player.safe = true
	_player.weapon.holstered = true
	_showcase.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_showcase.process_mode = Node.PROCESS_MODE_ALWAYS
	_showcase.near = 0.03
	_showcase.far = 400.0
	add_child(_showcase)
	world.traffic.notice.connect(_hud.banner)
	training.finished.connect(_on_challenge_finished)
	training.process_mode = Node.PROCESS_MODE_PAUSABLE

	for i in interior.gun_spots.size():
		_racks.append(null)
		_hang(i)
		var spot := interior.gun_spots[i]
		var it := _add(Vector3(spot.x, spot.y - 0.3, spot.z - 0.5), 1.35, "equipar: " + Gun.PRIMARIES[i].title, 0.0, Callable())
		it.used.connect(_use_rack.bind(it, i))
		it.tapped.connect(_lend.bind(i))
		it.blocked = _rack_block.bind(it, i)
	_add(interior.bench + Vector3(0.9, 0, 0), 1.9, "personalizar as armas", 0.0, open_bench)
	_show_on_bench(Game.primary)
	_add(BaseInterior.SHELVES + Vector3(0, 1.3, 0.6), 2.0, "comprar equipamento", 0.0, func() -> void: main.open_panel(BasePanels.store()))
	# Pelos quatro lados da mesa
	_add(interior.map_table + Vector3(0, 1.3, 0), 4.8, "abrir o mapa das missões", 0.0, open_map).needs_sight = false
	_add(interior.cabinet + Vector3(0, -0.4, 0.6), 3.0, "ver carreira, esquadrão, medalhas e dossiês", 0.0, open_records)
	for item in interior.hangar.exhibits:
		_add(item.pos, 3.0, "ver a ficha: " + item.info.name, 0.0, open_card.bind(item)).needs_sight = false
	_challenge = _add(interior.range_console + Vector3(0, 1.2, 0.3), 1.8, "", 0.0, _toggle_challenge)
	_build_lift_posts()
	_setup_island()
	_setup_drills()
	if Game.start_on_carrier:
		Game.start_on_carrier = false
		transfer(true)


func _setup_island() -> void:
	var origin := Island.ORIGIN + Vector3.UP
	_add(origin + Island.TABLE, 3.6, "planejar missão", 0, open_map).needs_sight = false
	_add(origin + Island.STORE, 3.0, "comprar armas e equipamentos", 0,
		func() -> void: main.open_panel(BasePanels.store())).needs_sight = false
	_add(origin + Island.RECORDS, 3.0, "ver carreira e esquadrão", 0, open_records).needs_sight = false
	_add(origin + Island.PORT, 3.5, "ir ao porta-aviões", 0, transfer.bind(true)).needs_sight = false
	world.add_child(BaseInterior.sign_board("ILHA  /  TRANSPORTE", SHUTTLE + Vector3.UP * 2.1, -PI / 2, 0.52))
	Kit.box(world, Vector3(0.1, 2.1, 0.1), SHUTTLE + Vector3.UP, Carrier.YELLOW)
	_add(SHUTTLE + Vector3.UP, 3.2, "voltar para a ilha", 0, transfer.bind(false)).needs_sight = false
	_boarding = _add(origin, 4.5, "", 0.5, _depart)
	_boarding.needs_sight = false
	_boarding.enabled = false


## O treinamento de veículos começa no balcão do instrutor, ao lado de cada veículo ou pela pausa.
func _setup_drills() -> void:
	drills.setup(main, world)
	add_child(drills)
	_hud.training = drills
	var field := TrainingField
	_add(field.spot(field.BOOTH) + Vector3.UP * 1.2, 3.4, "escolher um treino de veículos", 0, drills.choose).needs_sight = false
	_add(field.spot(field.TANK_STAND) + Vector3.UP, 5.0, "treinar com o tanque", 0,
		drills.choose.bind(VehicleTraining.Kind.TANK)).needs_sight = false
	_add(field.spot(field.PAD_A) + Vector3.UP, 7.0, "treinar com o helicóptero", 0,
		drills.choose.bind(VehicleTraining.Kind.HELI)).needs_sight = false
	var post := VehicleTraining.DECK_POST
	Kit.solid_box(Kit.body(world, post), Vector3(0.1, 2.1, 0.1), Vector3.UP * 1.05, Carrier.YELLOW)
	world.add_child(BaseInterior.sign_board("TREINO DE CAÇA", post + Vector3.UP * 2.1, PI / 2, 0.5))
	_add(post + Vector3.UP, 3.0, "treinar com o caça", 0, drills.choose.bind(VehicleTraining.Kind.JET)).needs_sight = false


func transfer(to_ship: bool) -> void:
	_player.global_position = (Vector3(0.6, Carrier.DECK, 33) if to_ship else Island.ORIGIN + Island.START) + Vector3.UP * 0.1
	_player.velocity = Vector3.ZERO
	_player.yaw = 0
	_player.pitch = 0
	_player.reset_physics_interpolation()
	_update_place()
	_update_view()
	_refresh()


func _on_island() -> bool:
	return _player.global_position.x > 45.0


func _on_field() -> bool:
	return TrainingField.covers(_player.global_position.x, _player.global_position.z) and _on_island()


func _prepare(index: int, night: bool) -> void:
	var draft := Plan.new(index, night)
	if plan and plan.index == index:
		draft = plan.copy()
		draft.night = night
	var panel := Planner.new(draft)
	panel.confirmed.connect(_confirm.bind(draft))
	panel.back.connect(open_map.bind(index))
	main.open_panel(panel)


func _confirm(draft: Plan) -> void:
	plan = draft
	if plan.soldiers:
		Progress.equip_squad(plan)
		# Descarte alterações de quem ficou na reserva ao fechar o rascunho.
		plan.gear.assign(Progress.roster.gear)
	main._resume()
	if not _on_island():
		transfer(false)
	var station: Vector3 = STOPS[plan.route]
	if plan.route == Plan.Route.FERRY:
		station = world.island.garage[plan.vehicle].position
	# Deixe a lancha de ligação disponível ao lado do embarque da missão marítima.
	if plan.route == Plan.Route.PORT:
		station.x += 6.5
	_boarding.pos = Island.ORIGIN + station + Vector3.UP
	_boarding.action = "embarcar para " + MissionList.ALL[plan.index].title
	if plan.route == Plan.Route.FERRY:
		_boarding.action += "  ·  " + PatrolVehicle.LABELS[plan.vehicle]
	_boarding.enabled = true
	var team := world.island.team
	for child in team.get_children():
		child.queue_free()
	# Na vaga do jipe, o mecânico já ocupa o lado esquerdo.
	var side := 1.0 if plan.route == Plan.Route.FERRY and plan.vehicle == PatrolVehicle.Kind.JEEP else -1.0
	var space := 2.25 if plan.route == Plan.Route.FERRY else 3.3
	var roles := plan.roles
	for i in roles.size():
		var soldier := Island.soldier(roles[i], plan.gear_for(roles[i]))
		soldier.position = station + Vector3(side * space, 0, -1.3 + i * 1.3)
		soldier.rotation.y = side * PI / 2.0
		team.add_child(soldier)
	var team_text := "  ·  " + plan.team_names() if roles else ""
	_hud.banner("Plano confirmado  ·  " + plan.station() + team_text)
	_refresh()


func _depart() -> void:
	_boarding.enabled = false
	_departing = true
	main.start_trip.call_deferred(plan, true)


func welcome_back(home: Plan) -> void:
	world.island.heli.show()
	var pad := Island.ORIGIN + Island.PAD
	_player.global_position = pad + Vector3(3.1, 0.1, 0)
	_player.yaw = -0.62
	_player.pitch = 0
	_player.reset_physics_interpolation()
	var survivors := home.roles
	for i in survivors.size():
		var c := Crew.new(Crew.KHAKI, Crew.Pose.GUARD)
		c.position = pad + Vector3(-2.6 - i * 1.1, 0, i - 1)
		world.add_child(c)
		c.walk([Vector3(c.position.x, pad.y, 6), Island.ORIGIN + Vector3(14 + i, 0, 6),
			Island.ORIGIN + Island.RECORDS + Vector3(-4 + 0.5 * i, 0, 1)])
		c.arrived.connect(func(who: Crew) -> void: who.queue_free())
	_hud.banner("Você voltou à ilha" if survivors.is_empty() else "De volta à ilha com " + home.team_names())


func _build_lift_posts() -> void:
	var hole := BaseCarrier.LIFT
	for y: float in [Carrier.DECK, BaseInterior.FLOOR]:
		var at := Vector3(hole.position.x - 0.7, y, hole.get_center().y)
		var post := Kit.body(world, at)
		Kit.solid_box(post, Vector3(0.35, 1.05, 0.35), Vector3(0, 0.52, 0), Carrier.YELLOW)
		var button := Kit.box(post, Vector3(0.14, 0.14, 0.06), Vector3(0.18, 0.9, 0), Color.GREEN)
		button.material_override = Kit.mat(Color(0.3, 1.0, 0.45), 1.8)
		post.add_child(BaseInterior.sign_board("ELEVADOR", Vector3(-0.2, 1.35, 0), -PI / 2.0, 0.28))
		var it := _add(at + Vector3(0, 1.1, 0), 2.3, "", 0.0, world.lift.toggle)
		it.needs_sight = false
		it.blocked = func() -> String:
			it.action = "usar o elevador" if world.lift.is_down() == (y < BELOW) else "chamar o elevador"
			return "Elevador em movimento: suba na plataforma" if world.lift.moving() else ""


func _process(delta: float) -> void:
	if _departing:
		_hud.markers.clear()
		_hud.set_objectives("EM TRÂNSITO", [])
		return
	if drills.active():
		_update_view()
		_hud.set_objectives(drills.title(), drills.goals())
		_hud.markers = drills.marks()
		return
	_update_place()
	_update_view()
	_restock(delta)
	_challenge.action = "encerrar o desafio" if training.running() else "começar o desafio de %d segundos" % int(TrainingRange.TIME)
	_refresh()


func _update_place() -> void:
	var now := FIELD if _on_field() else ("Ilha" if _on_island() else BaseInterior.place_at(_player.global_position))
	if now == place:
		return
	place = now
	var training_now := place == "Campo de treinamento"
	_player.weapon.holstered = not training_now
	_hud.lower_banner(training_now)
	if training_now:
		_hud.banner("Fogo liberado: a munição não acaba")
	elif training.running():
		training.cancel()
		_hud.banner("Desafio cancelado")
	if (place in PLACES or place == FIELD) and place not in Progress.visited:
		Progress.visit(place)
		Sfx.play("done", -8.0, 0.0)


## Só desenha o que dá para ver: por cima, o convés; por baixo, as salas.
func _update_view() -> void:
	var p := _player.global_position
	var near := _near(BaseCarrier.HATCH, 16.0) or _near(BaseCarrier.LIFT, 22.0)
	interior.visible = not _on_island() and (p.y < Carrier.DECK - 0.5 or near)
	world.traffic.visible = _on_island() or p.y > BELOW or near


func _near(hole: Rect2, reach: float) -> bool:
	return hole.grow(reach).has_point(Vector2(_player.global_position.x, _player.global_position.z))


func _restock(delta: float) -> void:
	var w := _player.weapon
	for g in w.guns:
		g.reserve = g.max_reserve
	_refill = _refill + delta if w.grenades < w.max_grenades else 0.0
	if _refill > GRENADE_REFILL:
		_refill = 0.0
		w.grenades += 1


func _refresh() -> void:
	var goals: Array[Dictionary] = []
	var marks: Array[Dictionary] = []
	if _on_field():
		goals.append({"text": "Treino opcional, com munição infinita", "plain": true})
		for c in VehicleTraining.COURSES:
			var best: float = Progress.trials.get(c.id, 0.0)
			goals.append({"text": "Prova de %s: %s" % [c.title.to_lower(), Career.lap(best) if best > 0.0 else "sem tempo"], "plain": true})
		marks.append({"pos": TrainingField.spot(TrainingField.BOOTH) + Vector3.UP * 5.6, "text": "Instrutor"})
		marks.append({"pos": TrainingField.spot(TrainingField.TANK_STAND) + Vector3.UP * 4.0, "text": "Tanque"})
		marks.append({"pos": TrainingField.spot(TrainingField.PAD_A) + Vector3.UP * 5.0, "text": "Helicóptero"})
		_hud.set_objectives("BASE MILITAR  ·  INSTRUÇÃO", goals)
		_hud.markers = marks
		return
	if _on_island():
		var table := Island.ORIGIN + Island.TABLE + Vector3.UP * 1.7
		if plan and _boarding.enabled:
			goals.append({"text": MissionList.ALL[plan.index].title + ("  ·  Noite" if plan.night else "  ·  Dia"), "plain": true})
			goals.append({"text": "Embarque no setor indicado", "plain": true})
			marks.append({"pos": _boarding.pos + Vector3.UP * 2.3, "text": plan.station()})
			marks.append({"pos": table, "text": "Rever plano"})
		else:
			goals.append({"text": "Escolha uma missão na mesa de operações", "plain": true})
			marks.append({"pos": table, "text": "Planejar missão"})
			marks.append({"pos": Island.ORIGIN + Island.PORT + Vector3.UP * 2, "text": "Porta-aviões"})
			if FIELD not in Progress.visited:
				marks.append({"pos": Island.ORIGIN + Island.GATE + Vector3.UP * 3, "text": "Treino de veículos"})
		_hud.set_objectives("BASE MILITAR  ·  ILHA", goals)
		_hud.markers = marks
		return
	if place == "Campo de treinamento":
		if training.running():
			goals.append({"text": "Tempo: %d s" % ceili(training.left if training.left > 0.0 else TrainingRange.TIME), "plain": true})
			goals.append({"text": "Pontos: %d" % training.score, "plain": true})
			goals.append({"text": "Alvos derrubados: %d" % training.downs, "plain": true})
		else:
			goals.append({"text": "Mais longe, mais pontos. Cabeça vale o dobro", "plain": true})
			goals.append({"text": "Recorde: %d pontos" % Progress.range_best, "plain": true})
	elif not PLACES.all(func(p: String) -> bool: return p in Progress.visited):
		for p in PLACES:
			goals.append({"text": p, "done": p in Progress.visited})
	_hud.set_objectives("PORTA-AVIÕES" + ("  ·  " + place.to_upper() if place != "" else ""), goals)
	# Os marcadores são só para quem ainda não conhece o lugar.
	if _player.global_position.y > BaseInterior.ROOF:
		marks.append({"pos": SHUTTLE + Vector3.UP * 2.8, "text": "Ilha"})
		if not Progress.lessons.any(func(id: String) -> bool: return id.begins_with("caca")):
			marks.append({"pos": VehicleTraining.DECK_POST + Vector3.UP * 2.8, "text": "Treino de caça"})
		if not PLACES.all(func(p: String) -> bool: return p in Progress.visited):
			marks.append({"pos": BaseCarrier.DOOR + Vector3(0, 1.8, 0), "text": "Descer às salas"})
	elif place == "" or place == "Hangar":
		var doors := {"Arsenal": Vector3(-2, 8, 17), "Sala de operações": Vector3(-2, 8, 27.9), "Alojamento": Vector3(2, 8, 27.9),
			"Hangar": Vector3(0, 8, 34), "Campo de treinamento": Vector3(0, 8, 8)}
		for p: String in doors:
			if p not in Progress.visited:
				marks.append({"pos": doors[p], "text": p})
	_hud.markers = marks


# --- Arsenal -----------------------------------------------------------------

## Pendura na parede a arma `i`, com as peças atuais.
func _hang(i: int) -> void:
	if _racks[i]:
		_racks[i].queue_free()
	var g := _display_gun(i, 1.45)
	g.position = interior.gun_spots[i] + Vector3(0.25, 0, 0)
	g.rotation.y = PI / 2.0
	_racks[i] = g
	interior.add_child(g)


func _display_gun(i: int, size: float) -> Gun:
	var g := Gun.primary(i)
	g.left.hide()
	g.right.hide()
	g.held_grenade.hide()
	g.mag.visible = not g.shell_by_shell
	g.scale = Vector3.ONE * size
	return g


## A arma principal nas mãos: a emprestada ou a do jogador.
func _in_hands() -> int:
	return _lent if _lent >= 0 else Game.primary


## A arma que ainda não é do jogador se pega emprestada com um toque; comprar exige segurar a tecla.
func _rack_block(it: Interactable, i: int) -> String:
	var title: String = Gun.PRIMARIES[i].title
	it.tap_action = ""
	if Progress.owns_gun(i):
		it.action = "equipar: " + title
		it.hold = 0.0
		return title + " já está com você" if _in_hands() == i else ""
	var info := Career.GUNS[i]
	var block := Progress.buy_block(info.price, info.rank)
	if block != "":
		it.action = "treinar com: %s  ·  %s  ·  %s" % [title, Career.cash(info.price), block]
		it.hold = 0.0
		return "%s emprestada  ·  %s  ·  %s" % [title, Career.cash(info.price), block] if _lent == i else ""
	it.action = "comprar: %s  ·  %s" % [title, Career.cash(info.price)]
	it.hold = 0.8
	if _lent != i:
		it.tap_action = "treinar com: " + title
		it.action = "comprar  ·  " + Career.cash(info.price)
	return ""


func _use_rack(it: Interactable, i: int) -> void:
	if Progress.owns_gun(i):
		_equip(i)
	elif it.hold <= 0.0:
		_lend(i)
	elif Progress.buy(Career.gun_id(i), Career.GUNS[i].price, Career.GUNS[i].rank):
		_equip(i)


## Só troca o que está nas mãos: a arma escolhida para as missões continua a mesma.
func _lend(i: int) -> void:
	_lent = i
	_player.weapon.equip(i)
	Sfx.play("swap")
	_hud.banner("%s só para o treino. Nas missões, você leva: %s" % [Gun.PRIMARIES[i].title, Gun.PRIMARIES[Game.primary].title])
	_show_on_bench(i)


func _equip(i: int) -> void:
	_lent = -1
	main._equip(i)
	Sfx.play("swap")
	_hud.banner("%s com você. Teste no campo ao lado" % Gun.PRIMARIES[i].title)
	_show_on_bench(i)


func _show_on_bench(i: int) -> void:
	if _bench_gun:
		_bench_gun.queue_free()
	_bench_index = i
	_bench_gun = _display_gun(i, 1.0)
	_bench_gun.position = interior.bench
	interior.add_child(_bench_gun)


func open_bench() -> void:
	var panel := BasePanels.bench(_bench_index)
	panel.weapon_changed.connect(_show_on_bench)
	panel.part_changed.connect(func(index: int) -> void:
		_show_on_bench(index)
		_hang(index)
		if index == _in_hands() and Progress.owns_gun(index):
			_player.weapon.equip(index))
	_focus = interior.bench + Vector3(0, -0.04, -0.62)
	_look_at_exhibit(_focus + Vector3(1.25, 0.24, 0), 0.0)
	main.open_panel(panel)


# --- Fichas, mapa e medalhas -------------------------------------------------

func open_card(item: Dictionary) -> void:
	var node: Vehicle = item.node
	var inward := signf(item.pos.x - node.global_position.x)
	var size := 13.0 if node is Jet else (11.0 if node is Chopper else (8.5 if node is Tank else (4.2 if item.info.get("kind", -1) in [PatrolVehicle.Kind.BIKE, PatrolVehicle.Kind.DRONE] else 7.2)))
	# O veículo fica à esquerda, e a ficha, à direita.
	_focus = node.global_position + Vector3(0, 0.9, 0) + Vector3(0, 0, size * 0.25 * -inward)
	_look_at_exhibit(node.global_position + Vector3(inward * size, size * 0.36, size * 0.12), 0.2)
	main.open_panel(BasePanels.card(item.info))


func open_map(selected := -1) -> void:
	if _departing:
		return
	var panel := BasePanels.missions(plan.index if plan and selected < 0 else selected)
	panel.mission_chosen.connect(_prepare)
	main.open_panel(panel)


func open_records() -> void:
	main.open_panel(BasePanels.records())


## Panorama da ilha e do navio atrás da tela inicial.
func title_view() -> void:
	_update_view()
	_focus = Vector3(112, -7, 13)
	_look_at_exhibit(Vector3(196, 65, 85), 0.12)


## Câmera própria da ficha e da bancada, que balança devagar em volta do objeto.
func _look_at_exhibit(from: Vector3, sway: float) -> void:
	_from = from
	_sway = sway
	_show_t = 0.0
	_showcase.fov = 50.0
	_place_showcase()
	_showcase.make_current()


func _place_showcase() -> void:
	var around := (_from - _focus).rotated(Vector3.UP, sin(_show_t * 0.5) * _sway)
	_showcase.look_at_from_position(_focus + around, _focus)


## Chamado por main.gd quando o painel fecha.
func panel_closed() -> void:
	# A emprestada que foi comprada na bancada ou na loja passa a ser a arma do jogador.
	if _lent >= 0 and Progress.owns_gun(_lent):
		_equip(_lent)
	_player.camera.make_current()


func _notification(what: int) -> void:
	if what == NOTIFICATION_READY:
		# A câmera da ficha se move com o jogo parado.
		get_tree().process_frame.connect(_swing)
	elif what == NOTIFICATION_EXIT_TREE and get_tree().process_frame.is_connected(_swing):
		get_tree().process_frame.disconnect(_swing)


func _swing() -> void:
	if _showcase.is_current():
		_show_t += get_process_delta_time()
		_place_showcase()


# --- Treino ------------------------------------------------------------------

func _toggle_challenge() -> void:
	if training.running():
		training.cancel()
		_hud.banner("Desafio encerrado")
	else:
		training.start()
		_hud.banner("Derrube o máximo de alvos em %d segundos" % int(TrainingRange.TIME))


func _on_challenge_finished(score: int, record: bool, medals: Array[String]) -> void:
	var text := "Novo recorde: %d pontos!" % score if record else "Fim do desafio: %d pontos" % score
	if not medals.is_empty():
		text += "  Medalha: " + ", ".join(medals)
	_hud.banner(text)
	interior.refresh_records()
