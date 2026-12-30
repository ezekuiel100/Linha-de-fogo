extends Node3D
## Partida: monta o mapa, cria os personagens, cuida dos menus e do resultado.
## Qual mapa e quais objetivos usar vem de mission_list.gd.

var world: World
var player: Player
var hud: Hud
var mission: Mission
var squad: Squad
var enemies: Array[Enemy] = []
var finished := false
var ready_to_play := false
const Trip := preload("res://scripts/mission_trip.gd")
var trip: Trip
var _won := false
## Estado ao encerrar a tentativa, compartilhado pelo relatório e pela extração.
var _survivors := {}

var _level: Node3D
var _kills := 0
var _headshots := 0
var _wrecks := 0
var _time := 0.0
## Menor parte da vida a que o jogador ou o veículo dele chegou.
var _lowest := 1.0
## Pastas ainda no mapa e o que se usa para recolher cada uma.
var _dossiers: Array[Dossier] = []
## Oficiais que já conseguiram reforços.
var _callers := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_level = Node3D.new()
	var level := _level
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(level)
	level.add_child(Fx.new())
	level.add_child(Voices.new())
	world = MissionList.make_world(Game.mission)
	if not Game.at_base() and MissionList.ALL[Game.mission].get("night_only", false):
		Game.night = true
	if Game.night:
		world.weather = MissionList.ALL[Game.mission].weather
	level.add_child(world)

	player = Player.new()
	player.position = world.ground(world.player_spawn.x, world.player_spawn.z, 0.1)
	level.add_child(player)
	player.camera.far = world.view_distance
	for p in world.ammo_points:
		var crate := Interactable.new(p + Vector3(0, 0.4, 0), 2.2, "pegar munição")
		crate.blocked = func() -> String: return "Munição completa" if player.weapon.is_full() else ""
		crate.used.connect(player.weapon.refill)
		player.interactables.append(crate)

	hud = Hud.new()
	add_child(hud)
	hud.bind(player)
	hud.start_pressed.connect(_start)
	hud.resume_pressed.connect(_resume)
	hud.restart_pressed.connect(_restart)
	hud.title_pressed.connect(_to_title)
	hud.mission_chosen.connect(_choose)
	hud.primary_chosen.connect(_equip)
	hud.loadout_pressed.connect(_to_briefing)
	hud.base_pressed.connect(_to_base)
	hud.carrier_pressed.connect(_to_base.bind(true))
	hud.status = progress_lines
	hud.map_pressed.connect(func() -> void: (mission as BaseMission).open_map())
	player.died.connect(_finish.bind(false))
	player.weapon.hit_enemy.connect(func(_killed: bool, head: bool) -> void:
		if head:
			_headshots += 1)

	# O mapa de navegação só responde depois que a física sincroniza.
	var nav_map := get_world_3d().navigation_map
	while NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		await get_tree().physics_frame
	# Ao reiniciar, a região anterior pode continuar válida por alguns quadros.
	# Só libere a infantaria quando a malha deste cenário estiver disponível.
	while world.navigation_mesh.get_polygon_count() > 0 \
			and NavigationServer3D.map_get_closest_point_owner(nav_map, player.position) != world.get_rid():
		await get_tree().physics_frame
	for data in world.enemy_spawns:
		var e := Enemy.new()
		e.position = data.pos
		e.rotation.y = data.get("yaw", PI) # de frente para a entrada
		e.stationary = data.tower
		e.route = data.route
		e.kind = data.get("kind", Enemy.Kind.SOLDIER)
		add_enemy(e)
	hud.enemies = enemies

	mission = MissionList.make_mission(Game.mission)
	mission.main = self
	mission.completed.connect(_finish.bind(true))
	mission.failed.connect(_finish.bind(false))
	if Game.mission in Game.Plan.SQUAD_MISSIONS and (not Game.operation or Game.operation.roles):
		squad = Squad.new()
		squad.player = player
		squad.world = world
		hud.squad = squad
		level.add_child(squad)
		mission.objective_done.connect(squad.celebrate)
	level.add_child(mission)
	if not Game.at_base():
		_place_dossiers()
	ready_to_play = true

	if Game.briefing_seen or Game.testing:
		_resume()
		if Game.arrival:
			var arrival := Game.arrival
			Game.arrival = null
			start_trip(arrival, false)
	else:
		get_tree().paused = true
		Game.capture_mouse(false)
		if Game.show_title:
			hud.show_title()
			if mission is BaseMission:
				mission.title_view()
		else:
			hud.show_briefing(Game.mission)


func add_enemy(e: Enemy) -> void:
	e.player = player
	e.sight_factor = world.weather.get("sight", 1.0)
	e.died.connect(_on_enemy_died)
	e.alarm_raised.connect(func(_e: Enemy) -> void: mission.alarmed = true)
	e.call_started.connect(func(_e: Enemy) -> void:
		hud.banner("Um oficial está chamando reforços: impeça!"))
	e.call_finished.connect(func(officer: Enemy) -> void:
		_callers[officer] = true
		mission.alarmed = true
		if not finished and mission.send_backup(officer):
			hud.banner("O oficial conseguiu: reforços a caminho"))
	_level.add_child(e)
	enemies.append(e)


## Blindado, canhão ou construção com vida; `brain` controla os inimigos.
func add_armor(a: Armor, brain: ArmorAI = null) -> void:
	_level.add_child(a)
	if a is Vehicle and a.team == Armor.Team.PLAYER:
		if Progress.has_gear("blindagem"):
			a.max_health *= 1.2
			a.health = a.max_health
		a.entry = Interactable.new(a.center(), 4.6, a.entry_action)
		a.entry.needs_sight = false
		a.entry.used.connect(player.enter.bind(a))
		player.interactables.append(a.entry)
	if a.team == Armor.Team.ENEMY:
		a.destroyed.connect(func(_a: Armor) -> void: _wrecks += 1)
	if brain:
		brain.armor = a
		brain.player = player
		brain.world = world
		a.add_child(brain)


func _process(delta: float) -> void:
	if not get_tree().paused and not finished and not trip:
		if mission and not mission.settled:
			_time += delta
		_watch_health()
		_watch_dossiers()


func _watch_health() -> void:
	var share := player.health / Player.MAX_HEALTH
	if player.vehicle:
		share = minf(share, player.vehicle.health / player.vehicle.max_health)
	_lowest = minf(_lowest, share)


# --- Estrelas, segredos e dossiês --------------------------------------------

func kills() -> int:
	return _kills


## Quais das três estrelas valem agora, na ordem de Secrets.star_texts().
func star_checks(won: bool) -> Array[bool]:
	var rules := Secrets.ALL[Game.mission]
	var feat := true
	if rules.has("low"):
		feat = _lowest >= rules.low
	elif rules.has("ward"):
		feat = hud.ward != null and hud.ward.health >= hud.ward.max_health * rules.ward
	elif rules.has("quiet"):
		feat = not mission.alarmed
	return [won, won and _time <= rules.par, won and feat]


## Andamento da partida para o menu de pausa, em pares [nome, valor].
func progress_lines() -> Array:
	var m := Game.mission
	return [["Tempo", Career.clock(_time)],
		["Segredos", "%d de %d" % [mission.secrets.size(), Secrets.ALL[m].secrets.size()]],
		["Dossiês", "%d de %d" % [Progress.dossiers_in(m), Secrets.ALL[m].dossiers.size()]]]


func _place_dossiers() -> void:
	var list: Array = Secrets.ALL[Game.mission].dossiers
	for i in list.size():
		if Progress.has_dossier(Game.mission, i):
			continue
		var d := Dossier.new()
		d.index = i
		var at: Vector3 = list[i].at
		d.position = world.ground(at.x, at.z, at.y)
		_level.add_child(d)
		_dossiers.append(d)
		var pick := Interactable.new(d.position + Vector3(0, 0.4, 0), 1.9, "pegar o dossiê")
		pick.used.connect(func() -> void:
			pick.enabled = false
			_dossiers.erase(d)
			d.queue_free()
			Sfx.play("done", -4.0, 0.0)
			hud.banner(Progress.find_dossier(Game.mission, i)))
		player.interactables.append(pick)


## A pé e por perto, o marcador da pasta aparece.
func _watch_dossiers() -> void:
	hud.finds.clear()
	for d in _dossiers:
		if player.vehicle == null and d.global_position.distance_to(player.global_position) < Dossier.REVEAL:
			hud.finds.append(d.global_position + Vector3(0, 1.0, 0))


func _input(event: InputEvent) -> void:
	if not ready_to_play or finished:
		return
	if event.is_action_pressed("night_vision") and Game.night and not hud.in_transit and not get_tree().paused:
		hud.toggle_night_vision()
	if event.is_action_pressed("pause") and Game.briefing_seen:
		if get_tree().paused:
			_resume()
		else:
			_pause()


func _notification(what: int) -> void:
	# Pausa sozinho ao trocar de janela com Alt+Tab.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and ready_to_play and not finished \
			and Game.briefing_seen and not Game.testing and not get_tree().paused:
		_pause()


func _start() -> void:
	Game.briefing_seen = true
	_resume()
	hud.banner(Settings.hint(MissionList.ALL[Game.mission].order))


func _pause() -> void:
	get_tree().paused = true
	Game.capture_mouse(false)
	hud.show_pause(trip.skip_action if trip else "jump")


func _resume() -> void:
	hud.hide_menu()
	if mission is BaseMission and not trip:
		mission.panel_closed()
	get_tree().paused = false
	Game.capture_mouse(true)


## Tela da base: bancada, mapa, medalhas ou ficha. Fecha com Esc ou com o botão dela.
func open_panel(panel: BasePanels) -> void:
	panel.closed.connect(_resume)
	get_tree().paused = true
	Game.capture_mouse(false)
	hud.open_panel(panel)


func _to_base(carrier := false) -> void:
	Game.show_title = false
	Game.briefing_seen = true
	if _won and Game.operation and mission is DesertMission and not carrier:
		var home: Game.Plan = Game.operation.copy()
		for role in home.roles:
			if not _survivors.get(home.soldiers[role], false):
				home.soldiers[role] = ""
		Game.arrival = home
	Game.operation = null
	if Game.at_base():
		_resume()
		mission.transfer(carrier)
		return
	Game.start_on_carrier = carrier
	Game.mission = Game.BASE
	Game.night = false
	_restart()


func _to_title() -> void:
	Game.show_title = true
	Game.briefing_seen = false
	Game.operation = null
	Game.mission = Game.BASE
	Game.night = false
	_restart()


func _to_briefing() -> void:
	Game.show_title = false
	Game.briefing_seen = false
	_restart()


func _equip(index: int) -> void:
	Game.set_primary(index)
	player.weapon.equip(index)


func start_trip(plan: Game.Plan, outbound: bool) -> void:
	trip = Trip.new()
	hud.in_transit = true
	hud.hide_menu()
	add_child(trip)
	trip.done.connect(_end_trip.bind(plan, outbound), CONNECT_ONE_SHOT)
	trip.begin(world, mission, plan, outbound)
	if player.seat:
		if world is DesertWorld:
			hold_until_shot()
			if squad:
				squad.stand_down()
		elif outbound:
			player.weapon.equip(plan.weapon)
		return
	player.hide()
	if world is DesertWorld:
		_level.process_mode = Node.PROCESS_MODE_DISABLED
		if squad:
			squad.hide()
	else:
		player.process_mode = Node.PROCESS_MODE_DISABLED


## Mantém o cenário e os alvos na física para que o primeiro tiro já possa acertar.
func hold_until_shot() -> void:
	for enemy in enemies:
		enemy.set_physics_process(false)
	player.weapon.fired.connect(_wake_enemies, CONNECT_ONE_SHOT)


func _wake_enemies() -> void:
	for enemy in enemies:
		enemy.set_physics_process(true)


func _end_trip(skipped: bool, plan: Game.Plan, outbound: bool) -> void:
	if outbound:
		# Ao volante, a própria missão começa na estrada, com a equipe do plano.
		if not skipped and plan.index == 0 and not plan.drive:
			Game.arrival = plan
		deploy(plan)
		return
	if player.seat:
		player.disembark()
		if player.weapon.fired.is_connected(_wake_enemies):
			player.weapon.fired.disconnect(_wake_enemies)
			_wake_enemies()
		if squad:
			squad.disembark()
	trip.queue_free()
	trip = null
	_level.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.show()
	player.camera.make_current()
	hud.in_transit = false
	hud.hide_menu()
	if mission is BaseMission:
		mission.welcome_back(plan)
	else:
		if squad:
			squad.show()
		if plan.route == Game.Plan.Route.HELI:
			mission.clear_landing()
		hud.banner(Settings.hint(MissionList.ALL[plan.index].order))


func deploy(plan: Game.Plan) -> void:
	Game.operation = plan
	Game.set_primary(plan.weapon)
	Game.set_difficulty(plan.difficulty)
	Game.show_title = false
	Game.briefing_seen = true
	Game.mission = plan.index
	Game.night = plan.night
	_restart()


func _choose(index: int, night := false) -> void:
	Game.show_title = false
	Game.briefing_seen = false
	var quick := Game.operation == null
	Game.operation = null
	if quick and index == Game.mission and night == Game.night:
		hud.show_briefing(index)
		return
	Game.mission = index
	Game.night = night
	_restart()


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_enemy_died(enemy: Enemy) -> void:
	enemies.erase(enemy)
	_kills += 1
	mission.enemy_down(enemy, _callers.has(enemy))


func _finish(won: bool) -> void:
	if finished:
		return
	# O resultado vale por este instante, e não pelo que acontecer até a tela aparecer.
	if won:
		mission.last_secrets()
	var checks := star_checks(won)
	finished = true
	_won = won
	if player.at_door():
		player.door_view(false)
	if squad:
		for member in squad.members:
			_survivors[member.soldier_id] = member.health > 0
		squad.stand_down()
	Sfx.play("win" if won else "lose", -4.0, 0.0)
	await get_tree().create_timer(0.6 if won else 1.8).timeout
	Game.capture_mouse(false)
	get_tree().paused = true
	var info := MissionList.ALL[Game.mission]
	var stats := "Tempo: " + Career.clock(_time)
	if info.has("wrecks"):
		stats += "     %s: %d" % [info.wrecks, _wrecks]
	else:
		stats += "     Abatidos: %d" % _kills
		stats += "     Veículos e canhões: %d" % _wrecks if _wrecks > 0 else "     Tiros na cabeça: %d" % _headshots
	var report := Progress.record_mission(Game.mission, Game.night, won, _time, {"kills": _kills, "headshots": _headshots,
		"wrecks": _wrecks, "shots": player.weapon.shots, "hits": player.weapon.hits},
		{"level": Game.difficulty, "stars": checks.count(true), "secrets": mission.secrets, "squad": _survivors})
	report.checks = checks
	hud.show_result(won, mission.victory_text() if won else info.lost, stats, report)
