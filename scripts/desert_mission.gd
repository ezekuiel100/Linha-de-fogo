class_name DesertMission
extends Mission
## Missão do deserto: explodir a antena, pegar os documentos e fugir de helicóptero.

enum Step { CAMP, SIGNAL, DEFEND, BOARD, LEAVING }

const FUSE := 9.0
## Distância da base da antena em que uma granada ou um foguete a derruba.
const BLAST_REACH := 3.5
const FLIGHT_TIME := 26.0
## Teto de inimigos em ação em volta do jogador, para o fim da missão não virar uma multidão.
## Quem guarda um lugar distante ou ainda não notou nada não conta.
const MAX_NEAR := 16
const NEAR := 70.0
const WAVE_MIN_DIST := 38.0
## Lugares fora da vista por onde chegam os reforços.
const WAVE_POINTS: Array[Vector3] = [
	# Em volta do acampamento.
	Vector3(46, 0, -68), Vector3(58, 0, -14), Vector3(10, 0, -76), Vector3(48, 0, 24),
	Vector3(-48, 0, -66), Vector3(32, 0, 48), Vector3(-44, 0, 30),
	# Pelo leito seco e pelas dunas, em volta da zona de pouso.
	Vector3(-64, 0, -28), Vector3(-72, 0, 46), Vector3(-98, 0, -36), Vector3(-138, 0, -36),
	Vector3(-116, 0, 64), Vector3(-142, 0, 54),
	# Perto da aldeia, do oásis e da estrada do sul.
	Vector3(-60, 0, 104), Vector3(44, 0, 100), Vector3(118, 0, 40)]

var step := Step.CAMP
var radio_down := false
var has_docs := false
var helicopter: Helicopter
var transport: PatrolVehicle

var _world: DesertWorld
var _radio: Interactable
var _docs: Interactable
var _signal: Interactable
var _board: Interactable
var _charge: Node3D
var _fuse := 0.0
var _arrival := 0.0


func _begin() -> void:
	_world = main.world
	if Game.operation:
		if Game.operation.route == Game.Plan.Route.FERRY:
			_prepare_vehicle(Game.operation)
		else:
			_player.yaw = -PI / 2.0
			if Game.arrival == null:
				clear_landing()
	_radio = _add(_world.radio_point, 2.2, "armar o explosivo", 2.5, _on_charge_armed)
	_docs = _add(_world.docs_point, 2.1, "pegar os documentos", 1.2, _on_docs_taken)
	_signal = _add(landing(1.0), 5.0, "soltar a fumaça", 1.2, _on_signal)
	_signal.enabled = false
	_signal.needs_sight = false
	add_to_group("grenade_targets")
	add_to_group("rocket_targets")
	_refresh()


func _prepare_vehicle(plan: Game.Plan) -> void:
	var at := DesertWorld.ROAD_START if plan.drive else DesertWorld.SOUTH_STOP
	transport = PatrolVehicle.new()
	transport.kind = plan.vehicle
	transport.world = _world
	transport.position = _world.ground(at.x, at.y)
	main.add_armor(transport)
	if plan.drive:
		_player.enter(transport)
		_player.third_person = true
		_player.pitch = -0.22
		_hud.banner(Settings.hint("{move}  Dirigir     {camera+}  Câmera     {interact+}  Sair"))


func landing(offset := 0.0) -> Vector3:
	return _world.ground(DesertWorld.LANDING.x, DesertWorld.LANDING.y, offset)


func clear_landing() -> void:
	var transport := Helicopter.new()
	transport.position = landing()
	_world.add_child(transport)
	transport.take_off()
	_after(9.0, transport.queue_free)


func _process(delta: float) -> void:
	if _fuse > 0.0:
		var before := _fuse
		_fuse -= delta
		# O bipe acelera nos últimos segundos.
		var beat := 1.0 if _fuse > 3.0 else 0.25
		if floorf(before / beat) != floorf(_fuse / beat):
			Sfx.play_at("beep", _charge.global_position, 2.0)
		if _fuse <= 0.0:
			_blow_radio()
	if _arrival > 0.0:
		_arrival = maxf(_arrival - delta, 0.0)
	_refresh()


func _on_charge_armed() -> void:
	_radio.enabled = false
	_charge = Node3D.new()
	_world.add_child(_charge)
	_charge.global_position = _world.radio_point + Vector3(0, -0.05, 0)
	Kit.box(_charge, Vector3(0.36, 0.24, 0.12), Vector3.ZERO, Color(0.55, 0.48, 0.3))
	Kit.box(_charge, Vector3(0.38, 0.05, 0.13), Vector3(0, 0.05, 0), Color(0.15, 0.15, 0.15))
	Kit.box(_charge, Vector3(0.08, 0.05, 0.02), Vector3(0, -0.04, 0.065), Color.RED).material_override = Kit.mat(Color(1, 0.1, 0.05), 5.0)
	_fuse = FUSE
	Sfx.play("done", -4.0, 0.0)
	_hud.banner("Explosivo armado: afaste-se!")


## A granada derruba a antena sozinha; se o explosivo já estiver armado, ele vai junto.
func grenade_blast(at: Vector3) -> void:
	if not radio_down and at.distance_to(_world.mast_base()) <= BLAST_REACH:
		_blow_radio()


func rocket_blast(at: Vector3, collider: Object) -> void:
	if not radio_down and (collider == _world._mast or at.distance_to(_world.mast_base()) <= BLAST_REACH):
		_blow_radio()


func _blow_radio() -> void:
	_fuse = 0.0
	_radio.enabled = false
	if _charge:
		Blast.at(_charge.global_position + Vector3(0, 0, 0.3), 9.0, 190.0)
		_charge.queue_free()
	_world.drop_mast()
	Fx.root.smoke_column(_world.radio_point + Vector3(0, 0.6, -0.4), Color(0.17, 0.15, 0.14), 0.7)
	radio_down = true
	objective_done.emit()
	if not has_docs:
		_hud.banner("Antena destruída! A explosão atraiu reforços")
	_send_wave(3)
	_check_camp()


func _on_docs_taken() -> void:
	_docs.enabled = false
	_world.docs.visible = false
	if not alarmed:
		reveal(1)
	has_docs = true
	objective_done.emit()
	Sfx.play("done", -4.0, 0.0)
	if not radio_down:
		_hud.banner("Documentos recuperados")
	_check_camp()


func _check_camp() -> void:
	if step != Step.CAMP or not (radio_down and has_docs):
		return
	step = Step.SIGNAL
	_signal.enabled = true
	_hud.banner("Objetivos cumpridos: fuja para a zona de pouso!")
	_after(2.0, _send_wave.bind(3))


func _on_signal() -> void:
	_signal.enabled = false
	step = Step.DEFEND
	Fx.root.smoke_column(landing(0.1) + Vector3(5.5, 0, 5.0), Color(0.5, 0.88, 0.48), 0.7)
	Sfx.play("throw")
	_hud.banner("Helicóptero a caminho: resista!")
	_arrival = FLIGHT_TIME
	helicopter = Helicopter.new()
	_world.add_child(helicopter)
	helicopter.landed.connect(_on_landed)
	# Vem do sul, para a porta ficar virada para o acampamento na decolagem.
	helicopter.arrive(landing() + Vector3(-25, 130, 235), landing(), FLIGHT_TIME)
	_after(3.0, _send_wave.bind(3, Enemy.Kind.HEAVY))
	_after(15.0, _send_wave.bind(2))


func _on_landed() -> void:
	step = Step.BOARD
	objective_done.emit()
	_hud.banner("Embarque no helicóptero!")
	_board = _add(landing(1.0), 4.6, "embarcar", 0.0, _on_board)
	_board.needs_sight = false


func _on_board() -> void:
	_board.enabled = false
	step = Step.LEAVING
	_hud.banner("")
	if main.squad:
		helicopter.take_aboard(main.squad)
		main.squad.stand_down()
	_player.board(helicopter.seat)
	_player.yaw = helicopter.rotation.y - PI / 2.0
	_player.pitch = -0.12
	helicopter.take_off()
	_after(6.5, completed.emit)


func enemy_down(enemy: Enemy, called: bool) -> void:
	if enemy.kind == Enemy.Kind.OFFICER and not called:
		reveal(0)


func send_backup(_officer: Enemy) -> bool:
	return _send_wave(_backup.size())


## Reforços surgem longe e de preferência fora da vista do jogador.
## `leader` é o tipo do primeiro; os demais são soldados comuns. Devolve se alguém veio.
func _send_wave(count: int, leader := Enemy.Kind.SOLDIER) -> bool:
	count = mini(count, MAX_NEAR - near_count())
	if count <= 0 or not _player.alive or step == Step.LEAVING:
		return false
	var options := WAVE_POINTS.filter(func(p: Vector3) -> bool:
		return p.distance_to(_player.global_position) > WAVE_MIN_DIST)
	options.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _wave_cost(a) < _wave_cost(b))
	for i in count:
		# Divide o grupo entre as duas melhores entradas.
		var center: Vector3 = options[i % 2]
		var guess := center + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		_spawn_hunter(guess, leader if i == 0 else Enemy.Kind.SOLDIER)
	return true


## Inimigos que já são problema do jogador: os reforços e quem está alerta por perto.
func near_count() -> int:
	return main.enemies.filter(func(e: Enemy) -> bool:
		return e.hunter or (e.state != Enemy.State.PATROL
			and e.global_position.distance_to(_player.global_position) < NEAR)).size()


func _wave_cost(p: Vector3) -> float:
	var at := _world.ground(p.x, p.z, 1.5)
	var eye := _player.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(eye, at, Game.LAYER_WORLD)
	var exposed := _player.camera.is_position_in_frustum(at) \
		and _world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	return eye.distance_to(at) + (200.0 if exposed else 0.0)


func _refresh() -> void:
	var goals: Array[Dictionary] = []
	var marks: Array[Dictionary] = []
	match step:
		Step.CAMP:
			var radio := "Derrube a antena com explosivo, granada ou bazuca"
			if _fuse > 0.0:
				radio = "Afaste-se da antena: %d s" % ceili(_fuse)
			goals = [{"text": radio, "done": radio_down},
				{"text": "Pegue os documentos na casa do oficial", "done": has_docs}]
			if _radio.enabled:
				marks.append({"pos": _world.radio_point + Vector3(0, 1.6, 0), "text": "Antena"})
			if not has_docs:
				marks.append({"pos": _world.docs_point + Vector3(0, 0.8, 0), "text": "Documentos"})
		Step.SIGNAL:
			goals = [{"text": "Chegue à zona de pouso e solte a fumaça", "done": false}]
			marks.append({"pos": landing(1.5), "text": "Zona de pouso"})
		Step.DEFEND:
			goals = [{"text": "Resista até o helicóptero pousar: %d s" % ceili(_arrival), "done": false}]
			if _player.global_position.distance_to(landing()) > 12.0:
				marks.append({"pos": landing(1.5), "text": "Zona de pouso"})
		Step.BOARD:
			goals = [{"text": "Embarque no helicóptero", "done": false}]
			marks.append({"pos": landing(2.2), "text": "Embarque"})
	_hud.set_objectives("OBJETIVOS" if goals.size() > 1 else "OBJETIVO", goals)
	_hud.markers = marks
