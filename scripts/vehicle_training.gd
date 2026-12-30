class_name VehicleTraining
extends Node
## Treinamento de veículos: exercícios do tanque, do helicóptero e do caça, treino livre e provas
## cronometradas. É opcional: nada nas missões depende dele. A munição não acaba.

enum Kind { TANK, HELI, JET }
## Exercícios em sequência, todos eles contra o relógio ou à vontade.
enum Mode { LESSON, TRIAL, FREE }

const COURSES: Array[Dictionary] = [
	{"id": "tanque", "title": "Tanque", "drills": [
		{"id": "pista", "title": "Pista de obstáculos", "text": "Passe pelos portais, contorne as barreiras e suba os morros sem derrubar os cones.",
			"tip": "{move}: dirigir     siga os portais acesos"},
		{"id": "torre", "title": "Torre e canhão", "text": "No posto de tiro, gire a torre e derrube um a um os alvos que se levantam em volta.",
			"tip": "Mouse: girar a torre     {fire}: canhão     {aim}: luneta"},
		{"id": "moveis", "title": "Alvos em movimento", "text": "Destrua cinco alvos que correm em trilhos. Mire no losango, à frente deles.",
			"tip": "Mire no losango à frente do alvo     {weapon_2}: munição mais veloz"}]},
	{"id": "helicoptero", "title": "Helicóptero", "drills": [
		{"id": "pouso", "title": "Decolar e pousar", "text": "Suba 15 metros, voe até o heliponto B e pouse dentro do círculo.",
			"tip": "{jump}: subir     {crouch}: descer     {move}: voar"},
		{"id": "pairar", "title": "Voo parado", "text": "Entre em cada área acesa e fique parado no ar por 6 segundos.",
			"tip": "Solte as teclas para parar no ar dentro da área acesa"},
		{"id": "argolas", "title": "Voo entre obstáculos", "text": "Atravesse nove argolas entre postes, por baixo do pórtico e em volta do prédio.",
			"tip": "Atravesse as argolas na ordem     cuidado com os postes"},
		{"id": "foguetes", "title": "Disparo de foguetes", "text": "Destrua três alvos parados e três em movimento, todos com foguetes.",
			"tip": "{aim}: foguetes     eles seguem a mira e alcançam 160 m"}]},
	{"id": "caca", "title": "Caça", "drills": [
		{"id": "decolagem", "title": "Decolagem", "text": "Saia pela catapulta do porta-aviões e ganhe altura.",
			"tip": "Segure {move_forward} para decolar     o nariz segue o olhar"},
		{"id": "manobras", "title": "Manobras aéreas", "text": "Suba, mergulhe e faça curvas fechadas por nove argolas em volta do navio.",
			"tip": "{move_back}: frear nas curvas     {sprint}: curva fechada"},
		{"id": "misseis", "title": "Mira travada e mísseis", "text": "Mantenha cada alvo no centro da tela até travar e lance o míssil.",
			"tip": "Segure o alvo na mira até travar     {aim}: míssil"},
		{"id": "combate", "title": "Combate aéreo", "text": "Enfrente um caça e depois uma dupla. Eles atiram de verdade, mas o seu avião é refeito.",
			"tip": "{fire}: canhão     {aim}: míssil     {grenade}: iscas contra mísseis"},
		{"id": "pouso", "title": "Pouso no porta-aviões", "text": "Alinhe-se atrás do navio, reduza e pegue o cabo de parada.",
			"tip": "Volte por trás do navio e segure {move_back} quando aparecer o aviso"}]},
]
## Pontos acrescentados ao relógio da prova, em segundos.
const CONE_FAULT := 2.0
const BUMP_FAULT := 5.0
const WRECK_FAULT := [10.0, 10.0, 20.0]
const REST := 2.4

const HOLD := 6.0
const CLIMB := 15.0
const JET_CLIMB := 70.0
const PAD_REACH := 7.0
## Posto no convés de onde se entra no caça.
const DECK_POST := Vector3(1.2, Carrier.DECK, -5.0)
## Argolas do caça, na ordem.
const LOOPS: Array[Vector3] = [Vector3(-6, 70, -520), Vector3(-130, 150, -860), Vector3(-430, 230, -1010),
	Vector3(-780, 300, -900), Vector3(-1010, 200, -600), Vector3(-1040, 90, -220), Vector3(-800, 45, 130),
	Vector3(-400, 110, 330), Vector3(-60, 160, 480)]
const LOOP_RADIUS := 34.0
## Centro das voltas dos alvos voadores.
const DRONES: Array[Vector3] = [Vector3(0, 160, 900), Vector3(350, 220, 600), Vector3(-300, 140, 700), Vector3(200, 260, 1000)]
const WAVES: Array[int] = [1, 2]
## Alvos parados dos foguetes; os outros correm nos trilhos.
const ROCKET_STILL: Array[Vector3] = [Vector3(-36, 0, -6), Vector3(18, 0, -8), Vector3(76, 0, 4)]

var kind := Kind.TANK
var mode := Mode.LESSON
## Exercício atual, como posição em COURSES[kind].drills.
var drill := 0
var vehicle: Vehicle
var time := 0.0
var faults := 0.0
## Alvos derrubados no treino livre.
var downs := 0

var _main: Node
var _world: BaseWorld
var _player: Player
var _hud: Hud
var _parked: Dictionary[Kind, Vehicle] = {}
var _rings: Array[TrainingRing] = []
var _targets: Array[TrainingTarget] = []
var _flyers: Array[Jet] = []
## Próxima passagem, alvo ou onda do exercício.
var _at := 0
var _hold := 0.0
var _last := Vector3.ZERO
var _clock := false
## Pausa entre dois exercícios, e o que vem depois dela.
var _rest := 0.0
var _climbed := false
var _result := ""


func setup(main: Node, world: BaseWorld) -> void:
	_main = main
	_world = world
	_player = main.player
	_hud = main.hud
	_world.field.cone_down.connect(func() -> void:
		if active() and _is("pista"):
			_fault(CONE_FAULT, "Cone derrubado"))


func _ready() -> void:
	_park(Kind.TANK)
	_park(Kind.HELI)


func active() -> bool:
	return vehicle != null


func course() -> Dictionary:
	return COURSES[kind]


func lesson_id(which: Kind, index: int) -> String:
	return "%s_%s" % [COURSES[which].id, COURSES[which].drills[index].id]


func _is(id: String) -> bool:
	return mode != Mode.FREE and course().drills[drill].id == id


# --- Sessão ------------------------------------------------------------------

## Abre a tela de escolha, com o veículo pedido em vista.
func choose(which := -1) -> void:
	var panel := TrainingPanel.new(kind if which < 0 else which)
	panel.chosen.connect(func(what: Kind, how: Mode, from: int) -> void:
		_main._resume()
		start(what, how, from))
	_main.open_panel(panel)


func start(which: Kind, how: Mode, from := 0) -> void:
	_clear(which)
	kind = which
	mode = how
	drill = from if how == Mode.LESSON else 0
	time = 0.0
	faults = 0.0
	downs = 0
	_clock = false
	_result = ""
	_world.field.renew()
	if kind == Kind.JET:
		_world.traffic.suspend(true)
	elif _parked.has(kind):
		_parked[kind].queue_free()
		_parked.erase(kind)
	_make_vehicle()
	_begin_drill()


## Do menu de pausa: refaz o exercício ou a prova desde o começo.
func restart() -> void:
	_main._resume()
	start(kind, mode, drill)


func quit() -> void:
	_main._resume()
	stop()


## Encerra e devolve o jogador ao lugar em que se entra no veículo.
func stop() -> void:
	if not active():
		return
	var was := kind
	_clear(-1)
	_player.global_position = _post(was)
	_player.velocity = Vector3.ZERO
	_player.yaw = 0.0 if was == Kind.JET else PI
	_player.pitch = 0.0
	_player.reset_physics_interpolation()
	_hud.banner("Treinamento encerrado")


static func _post(which: Kind) -> Vector3:
	match which:
		Kind.TANK: return TrainingField.spot(TrainingField.TANK_STAND + Vector3(5.5, 0.1, 1))
		Kind.HELI: return TrainingField.spot(TrainingField.PAD_A + Vector3(0, 0.1, -10.5))
	return DECK_POST + Vector3(0.6, 0.1, 2.0)


## Desfaz a sessão atual. `next` é o veículo da próxima, ou -1.
func _clear(next: int) -> void:
	_empty()
	if vehicle == null:
		return
	if _player.vehicle == vehicle:
		_player.step_out(_player.global_position)
	_player.interactables.erase(vehicle.entry)
	vehicle.remove_from_group("armor")
	vehicle.queue_free()
	vehicle = null
	# O que ainda estiver voando não pode atingir a próxima sessão.
	for shot in Fx.root.get_children():
		if shot is Shell:
			shot.queue_free()
	if kind == Kind.JET:
		if next != Kind.JET:
			_world.traffic.suspend(false)
	elif next != kind:
		_park(kind)


func _empty() -> void:
	for node: Node in _rings + _targets + _flyers:
		if is_instance_valid(node):
			node.queue_free()
			if node is Armor:
				node.remove_from_group("armor")
	_rings.clear()
	_targets.clear()
	_flyers.clear()


## Veículo à mostra na vaga: não anda, não faz barulho nem conta como alvo.
func _park(which: Kind) -> void:
	var v: Vehicle = Tank.new() if which == Kind.TANK else Chopper.new()
	v.team = Armor.Team.PLAYER
	v.position = TrainingField.spot(TrainingField.TANK_STAND if which == Kind.TANK else TrainingField.PAD_A)
	v.rotation.y = 0.0 if which == Kind.TANK else -PI / 2.0
	_world.add_child(v)
	v.set_physics_process(false)
	v.remove_from_group("armor")
	for sound: AudioStreamPlayer3D in v.find_children("*", "AudioStreamPlayer3D", true, false):
		sound.stop()
	_parked[which] = v


## Os mesmos números das missões, para o que se aprende aqui valer lá.
func _make_vehicle() -> void:
	match kind:
		Kind.TANK:
			var tank := Tank.new()
			tank.max_health = 1000.0
			tank.reload_time = 2.6
			tank.shell_damage = 270.0
			tank.turn_rate = 1.15
			vehicle = tank
		Kind.HELI:
			var chopper := Chopper.new()
			chopper.max_health = 800.0
			var half := TrainingField.HALF
			chopper.area = Rect2(TrainingField.ORIGIN.x - half.x, -half.y, half.x * 2.0, half.y * 2.0).grow(6.0)
			chopper.bumped.connect(_fault.bind(BUMP_FAULT, "Batida"))
			vehicle = chopper
		Kind.JET:
			var jet := Jet.new()
			jet.max_health = 650.0
			vehicle = jet
	vehicle.team = Armor.Team.PLAYER
	vehicle.world = _world
	var from := _start_point()
	vehicle.position = from.at
	vehicle.rotation.y = from.yaw
	_main.add_armor(vehicle)
	vehicle.damaged.connect(_on_damaged)
	if vehicle is Jet and from.flying:
		vehicle.airborne()
	elif vehicle is Chopper and from.flying:
		vehicle._power = 1.0
	_player.enter(vehicle)


## Onde cada exercício começa, quando não se chega voando do anterior.
func _start_point() -> Dictionary:
	var id: String = course().drills[drill].id
	match kind:
		Kind.TANK:
			if id == "pista" and mode != Mode.FREE:
				return _point(TrainingField.spot(TrainingField.TANK_STAND), 0.0)
			return _point(TrainingField.spot(TrainingField.FIRING), -PI / 2.0)
		Kind.HELI:
			match id:
				"pairar": return _point(TrainingField.spot(TrainingField.PAD_B), PI / 2.0)
				"argolas": return _point(TrainingField.spot(Vector3(20, 9, 88)), -0.98, true)
				"foguetes": return _point(TrainingField.spot(Vector3(-84, 16, 34)), -PI / 2.0, true)
			return _point(TrainingField.spot(TrainingField.PAD_A), -PI / 2.0)
	match id:
		"manobras": return _point(Vector3(-6, 60, -190), 0.0, true)
		"misseis": return _point(Vector3(-60, 160, 330), PI, true)
		"combate": return _point(Vector3(0, 200, 300), 0.0, true)
		"pouso": return _point(Vector3(150, 130, 1250), 0.0, true)
	return _point(Vector3(Carrier.CATAPULT.x, Carrier.DECK, Carrier.CATAPULT.y), 0.0)


func _point(at: Vector3, yaw: float, flying := false) -> Dictionary:
	return {"at": at, "yaw": yaw, "flying": flying}


# --- Exercícios --------------------------------------------------------------

func _begin_drill() -> void:
	_empty()
	_at = 0
	_hold = 0.0
	_rest = 0.0
	_climbed = false
	_last = vehicle.center()
	if vehicle is Jet:
		vehicle.runway = _world.carrier if mode == Mode.FREE or _is("pouso") else null
	if mode == Mode.FREE:
		_begin_free()
		return
	var info: Dictionary = course().drills[drill]
	_hud.banner(Settings.hint(info.tip))
	match info.id:
		"pista":
			var spots: Array[Vector3] = []
			for gate in TrainingField.GATES:
				spots.append(TrainingField.spot(Vector3(gate.x, 0, gate.y)))
			_add_rings(TrainingRing.Kind.GATE, TrainingField.GATE_HALF, spots, TrainingField.spot(TrainingField.TANK_STAND),
				TrainingField.spot(TrainingField.FIRING))
		"torre":
			_next_pop_up()
		"moveis":
			for rail in TrainingField.RAILS:
				_add_target(rail.at, rail)
		"pairar":
			var spots: Array[Vector3] = []
			for zone in TrainingField.ZONES:
				spots.append(TrainingField.ORIGIN + zone)
			_add_rings(TrainingRing.Kind.ZONE, 6.0, spots)
		"argolas":
			var spots: Array[Vector3] = []
			for ring in TrainingField.RINGS:
				spots.append(TrainingField.ORIGIN + ring)
			_add_rings(TrainingRing.Kind.RING, TrainingField.RING_RADIUS, spots, TrainingField.ORIGIN + Vector3(20, 9, 88))
		"foguetes":
			for at in ROCKET_STILL:
				_add_target(at)
			for i in 3:
				_add_target(TrainingField.RAILS[i].at, TrainingField.RAILS[i])
		"manobras":
			_add_rings(TrainingRing.Kind.RING, LOOP_RADIUS, LOOPS, Vector3(-6, 60, -190))
		"misseis":
			for at in DRONES:
				_add_drone(at)
		"combate":
			_send_wave()


## À vontade: os alvos voltam sempre, e o relógio não corre.
func _begin_free() -> void:
	_hud.banner("Treino livre: use a pausa para trocar de exercício")
	match kind:
		Kind.TANK:
			for at in TrainingField.POP_UPS:
				_add_target(at, {}, 5.0)
			for rail in TrainingField.RAILS:
				_add_target(rail.at, rail, 5.0)
		Kind.HELI:
			for at in ROCKET_STILL:
				_add_target(at, {}, 5.0)
			for i in 3:
				_add_target(TrainingField.RAILS[i].at, TrainingField.RAILS[i], 5.0)
		Kind.JET:
			for at in DRONES:
				_add_drone(at)


## As passagens ficam viradas para o caminho entre a anterior e a seguinte.
func _add_rings(what: TrainingRing.Kind, wide: float, spots: Array[Vector3], from := Vector3.INF, end := Vector3.INF) -> void:
	for i in spots.size():
		var ring := TrainingRing.new(what, wide)
		ring.position = spots[i]
		_world.add_child(ring)
		if what != TrainingRing.Kind.ZONE:
			var before := spots[i - 1] if i > 0 else from
			var after := spots[i + 1] if i + 1 < spots.size() else (end if end.is_finite() else spots[i] * 2.0 - before)
			var way := before.direction_to(spots[i]) + spots[i].direction_to(after)
			if what == TrainingRing.Kind.GATE or vehicle is Chopper:
				way.y = 0.0
			ring.look_at(ring.position + way)
		_rings.append(ring)
	_rings[0].mark(TrainingRing.State.NEXT)


func _add_target(at: Vector3, rail := {}, comeback := 0.0) -> TrainingTarget:
	var t := TrainingTarget.new()
	t.position = TrainingField.spot(at)
	t.comeback = comeback
	if rail.is_empty():
		var to := TrainingField.spot(TrainingField.FIRING) - t.position
		t.rotation.y = atan2(-to.x, -to.z) + 0.5
	else:
		t.along = rail.along
		t.reach = rail.reach
		t.pace = rail.pace
		t.rotation.y = atan2(-rail.along.x, -rail.along.z)
	t.destroyed.connect(_on_target_down)
	_main.add_armor(t)
	_targets.append(t)
	return t


func _next_pop_up() -> void:
	if _at < TrainingField.POP_UPS.size():
		_add_target(TrainingField.POP_UPS[_at])


func _add_drone(at: Vector3) -> void:
	var way := 1.0 if _flyers.size() % 2 == 0 else -1.0
	var brain := TrainingDrone.new()
	brain.center = at
	brain.way = way
	_add_flyer(at + Vector3(brain.circle, 0, 0), 0.0 if way < 0.0 else PI, Color("d9682a"), 0.62, brain)


func _send_wave() -> void:
	var ahead := -vehicle.global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	var at := vehicle.global_position + ahead * 1100.0
	# Perto da borda, eles vêm do lado do navio.
	if Vector2(at.x, at.z).length() > 1450.0:
		ahead = Vector3(-vehicle.global_position.x, 0, -vehicle.global_position.z).normalized()
		at = vehicle.global_position + ahead * 1100.0
	var count := WAVES[_at]
	for i in count:
		var from := at + ahead.cross(Vector3.UP) * (i * 2 - count + 1) * 160.0
		from.y = maxf(maxf(180.0, vehicle.global_position.y + 30.0), _world.top(from.x, from.z) + 80.0)
		var brain := JetAI.new()
		brain.carrier = _world.carrier
		var foe := _add_flyer(from, atan2(ahead.x, ahead.z), Color(0.29, 0.26, 0.22), 0.88, brain)
		# Não cai com um míssil só: com munição infinita, a luta acabaria antes de começar.
		foe.max_health = 380.0
		foe.health = foe.max_health
		foe.agility = 0.78
		foe.mg_armor_damage = 6.0
		foe.missile_damage = 110.0
		foe.missile_speed = 215.0
		foe.missile_turn = 0.62


func _add_flyer(at: Vector3, yaw: float, paint: Color, pace: float, brain: ArmorAI) -> Jet:
	var j := Jet.new()
	j.world = _world
	j.paint = paint
	j.stripe = Color(0.68, 0.12, 0.09)
	j.size = 1.7
	j.max_health = 200.0
	j.pace = pace
	j.position = at
	j.rotation.y = yaw
	_main.add_armor(j, brain)
	j.airborne()
	j.destroyed.connect(_on_flyer_down)
	_flyers.append(j)
	return j


func _on_target_down(_target: Armor) -> void:
	downs += 1
	if _is("torre"):
		_at += 1
		get_tree().create_timer(0.5, false, true).timeout.connect(func() -> void:
			if active() and _is("torre") and _rest <= 0.0 and _targets.all(func(t: TrainingTarget) -> bool: return not t.alive):
				_next_pop_up())


func _on_flyer_down(who: Armor) -> void:
	downs += 1
	_flyers.erase(who)
	if mode == Mode.FREE:
		if _flyers.size() < 2:
			for at in DRONES:
				_add_drone(at)
	elif _is("combate") and _flyers.is_empty():
		_at += 1
		if _at < WAVES.size():
			_hud.banner("Um a menos. Agora vem uma dupla")
			_send_wave.call_deferred()


func _physics_process(delta: float) -> void:
	if not active():
		return
	if _player.vehicle != vehicle:
		stop()
		return
	_supply()
	if vehicle.velocity.length() > 0.6:
		_clock = true
	var here := vehicle.center()
	if _rest > 0.0:
		_rest -= delta
		if _rest <= 0.0:
			_after_rest()
	elif mode != Mode.FREE:
		if mode == Mode.TRIAL and _clock:
			time += delta
		if _advance(here, delta):
			_complete()
	elif kind == Kind.JET:
		_watch_landing()
	if active():
		_last = vehicle.center()


## Foguetes e mísseis nunca acabam. Iscas, fumaça e o calor da metralhadora seguem como na missão.
func _supply() -> void:
	if vehicle is Chopper:
		vehicle.rockets = Chopper.ROCKETS
	elif vehicle is Jet and vehicle.missiles < Jet.MISSILES:
		vehicle.rearm()


## Um passo do exercício atual. Devolve se ele terminou.
func _advance(here: Vector3, delta: float) -> bool:
	match course().drills[drill].id:
		"pista", "argolas", "manobras":
			if _rings[_at].passed(_last, here):
				_next_ring()
			return _at == _rings.size()
		"pairar":
			_hold = _hold + delta if _rings[_at].inside(here) else maxf(_hold - delta * 2.0, 0.0)
			if _hold >= HOLD:
				_hold = 0.0
				_next_ring()
			return _at == _rings.size()
		"torre":
			return _at == TrainingField.POP_UPS.size()
		"moveis", "foguetes":
			return _targets.all(func(t: TrainingTarget) -> bool: return not t.alive)
		"misseis":
			return _flyers.is_empty()
		"combate":
			return _at == WAVES.size()
		"decolagem":
			return vehicle.phase == Jet.Phase.FLYING and vehicle.global_position.y > JET_CLIMB
	# Pouso: no helicóptero, primeiro é preciso subir.
	if vehicle is Jet:
		return vehicle.phase == Jet.Phase.PARKED
	if not _climbed:
		_climbed = vehicle.altitude > CLIMB
		if _climbed:
			Sfx.play("done", -8.0, 0.0)
		return false
	var off: Vector3 = vehicle.global_position - TrainingField.spot(TrainingField.PAD_B)
	return vehicle.landed and Vector2(off.x, off.z).length() < PAD_REACH


func _next_ring() -> void:
	_rings[_at].mark(TrainingRing.State.DONE)
	_at += 1
	Sfx.play("beep", -5.0, 0.0, 1.5)
	if _at < _rings.size():
		_rings[_at].mark(TrainingRing.State.NEXT)


func _complete() -> void:
	var drills: Array = course().drills
	var last := drill == drills.size() - 1
	if mode == Mode.TRIAL and not last:
		Sfx.play("done", -6.0, 0.0)
		drill += 1
		_begin_drill()
		return
	Sfx.play("win" if last else "done", -5.0, 0.0)
	_rest = REST
	if mode == Mode.TRIAL:
		_finish_trial()
		return
	Progress.learn(lesson_id(kind, drill))
	_hud.banner("Exercício concluído: " + drills[drill].title if not last else "Treino completo. Experimente a prova cronometrada")


func _finish_trial() -> void:
	var total := time + faults
	var best: float = Progress.trials.get(course().id, 0.0)
	var medals := Progress.record_trial(course().id, total)
	var grade := Career.grade(course().id, total)
	_result = "%s  ·  %s" % [Career.lap(total), Career.GRADES[grade] if grade >= 0 else "sem medalha"]
	var text := "Prova concluída: " + _result
	if best <= 0.0 or total < best:
		text += "  ·  Novo recorde"
	if not medals.is_empty():
		text += "  ·  Medalha: " + ", ".join(medals)
	_hud.banner(text)
	_world.interior.refresh_records()


func _after_rest() -> void:
	if mode == Mode.LESSON and drill < course().drills.size() - 1:
		drill += 1
	else:
		mode = Mode.FREE
		_back_to_catapult()
	_begin_drill()


func _watch_landing() -> void:
	# De volta ao convés no treino livre, o caça vai de novo para a catapulta.
	var jet := vehicle as Jet
	if jet.phase == Jet.Phase.PARKED and jet.global_position.z > Carrier.CATAPULT.y + 6.0:
		_hold += get_physics_process_delta_time()
		if _hold > REST:
			_hold = 0.0
			_back_to_catapult()


func _back_to_catapult() -> void:
	if not vehicle is Jet or vehicle.phase != Jet.Phase.PARKED:
		return
	vehicle.global_position = Vector3(Carrier.CATAPULT.x, Carrier.DECK, Carrier.CATAPULT.y)
	vehicle.rotation = Vector3.ZERO
	vehicle.reset_physics_interpolation()
	_player.yaw = 0.0
	_player.pitch = 0.0


# --- Erros e estragos --------------------------------------------------------

## Na prova, cada erro soma segundos ao relógio. Fora dela, é só um aviso.
func _fault(seconds: float, text: String) -> void:
	if not active() or _rest > 0.0:
		return
	if mode == Mode.TRIAL:
		faults += seconds
		text += "  ·  +%d s" % int(seconds)
	_hud.banner(text)


## Aqui ninguém perde o veículo: o golpe fatal o refaz antes que ele seja destruído.
func _on_damaged(_from: Vector3) -> void:
	if vehicle.health > 0.0:
		return
	vehicle.health = vehicle.max_health
	vehicle.engine_damage = 0.0
	vehicle.broken_track = 0.0
	for m: Missile in get_tree().get_nodes_in_group("missiles"):
		if m.target == vehicle:
			m.queue_free()
	_fault(WRECK_FAULT[kind], ["Tanque refeito", "Helicóptero refeito", "Você foi abatido. Caça refeito"][kind])


# --- Tela --------------------------------------------------------------------

func title() -> String:
	return ["TREINO", "PROVA", "TREINO LIVRE"][mode] + "  ·  " + course().title.to_upper()


func controls() -> String:
	return [MissionList.IN_TANK, MissionList.IN_CHOPPER, MissionList.IN_JET][kind]


## Texto do exercício para a pausa.
func lesson_text() -> String:
	if mode == Mode.FREE:
		return "A munição não acaba, e os alvos voltam a aparecer."
	var info: Dictionary = course().drills[drill]
	return "%s. %s" % [info.title, info.text]


func facts() -> Array:
	var id: String = course().id
	var best: float = Progress.trials.get(id, 0.0)
	var list := [["Melhor tempo na prova", Career.lap(best) if best > 0.0 else "ainda não feita"],
		["Tempo para o ouro", Career.lap(Career.TRIALS[id][0])]]
	if mode == Mode.TRIAL:
		list.push_front(["Tempo", Career.lap(time + faults)])
	elif mode == Mode.LESSON:
		list.push_front(["Exercício", "%d de %d" % [drill + 1, course().drills.size()]])
	return list


func goals() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if mode == Mode.TRIAL:
		var clock := "Tempo: " + Career.lap(time + faults)
		if faults > 0.0:
			clock += "  (erros: +%d s)" % int(faults)
		list.append({"text": clock, "plain": true})
		list.append({"text": "Etapa %d de %d  ·  Ouro até %s" % [drill + 1, course().drills.size(), Career.lap(Career.TRIALS[course().id][0])], "plain": true})
	elif mode == Mode.LESSON:
		list.append({"text": "Exercício %d de %d  ·  %s" % [drill + 1, course().drills.size(), course().drills[drill].title], "plain": true})
	if mode == Mode.FREE:
		if _result != "":
			list.append({"text": "Prova: " + _result, "plain": true})
		list.append({"text": "Alvos derrubados: %d" % downs, "plain": true})
		list.append({"text": "Munição infinita", "plain": true})
	else:
		list.append({"text": _task(), "done": _rest > 0.0})
	return list


func _task() -> String:
	match course().drills[drill].id:
		"pista": return "Passe pelos portais: %d / %d" % [_at, _rings.size()]
		"argolas", "manobras": return "Atravesse as argolas: %d / %d" % [_at, _rings.size()]
		"torre": return "Derrube os alvos: %d / %d" % [_at, TrainingField.POP_UPS.size()]
		"pairar": return "Fique parado na área %d / %d: %.1f s" % [mini(_at + 1, _rings.size()), _rings.size(), HOLD - _hold]
		"moveis", "foguetes":
			var down := _targets.filter(func(t: TrainingTarget) -> bool: return not t.alive).size()
			return "Destrua os alvos: %d / %d" % [down, _targets.size()]
		"misseis": return "Derrube os alvos voadores: %d / %d" % [DRONES.size() - _flyers.size(), DRONES.size()]
		"combate": return "Vença o combate: onda %d / %d" % [mini(_at + 1, WAVES.size()), WAVES.size()]
		"decolagem": return "Decole e suba a %d m" % int(JET_CLIMB)
	if vehicle is Jet:
		return "Pouse no porta-aviões"
	return "Pouse no heliponto B" if _climbed else "Suba a %d m: %d m" % [int(CLIMB), int(vehicle.altitude)]


func marks() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if _rest <= 0.0 and _at < _rings.size():
		var ring := _rings[_at]
		var up := TrainingRing.GATE_TALL + 0.8 if ring.kind == TrainingRing.Kind.GATE else 0.0
		list.append({"pos": ring.global_position + Vector3.UP * up, "text": "%s %d" % [["Portal", "Argola", "Área"][ring.kind], _at + 1]})
	for t in _targets:
		# No treino livre são muitos: só os exercícios apontam cada um.
		if t.alive and mode != Mode.FREE:
			list.append({"pos": t.center() + Vector3.UP * 2.6, "text": "Alvo"})
	for j in _flyers:
		if j.alive:
			list.append({"pos": j.center() + Vector3.UP * 7.0, "text": "Caça inimigo" if _is("combate") else "Alvo", "armor": j})
	if _is("pouso") and _rest <= 0.0:
		if vehicle is Chopper:
			if _climbed:
				list.append({"pos": TrainingField.spot(TrainingField.PAD_B) + Vector3.UP * 3.0, "text": "Heliponto B"})
		elif vehicle.phase == Jet.Phase.FLYING:
			list.append(_runway_mark())
	elif mode == Mode.FREE and vehicle is Jet and vehicle.phase == Jet.Phase.FLYING:
		list.append(_runway_mark())
	return list


func _runway_mark() -> Dictionary:
	var end := _world.carrier.touchdown()
	var close: bool = vehicle.can_land()
	return {"pos": end + (Vector3(0, 8, 0) if close else SeaMission.APPROACH), "text": "Convés" if close else "Aproximação"}
