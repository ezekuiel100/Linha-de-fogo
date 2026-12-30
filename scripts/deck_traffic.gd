class_name DeckTraffic
extends Node3D
## O movimento no convés da base: caças que decolam e pousam, helicóptero de transporte,
## trator de carga e a tripulação de coletes coloridos.

const D := Carrier.DECK
## Onde a tropa espera o helicóptero.
const QUEUE: Array[Vector3] = [Vector3(17.6, D, -45), Vector3(18.4, D, -43.4), Vector3(17.2, D, -42)]
## Caminho entre o heliponto e a casinha da escada, por fora dos aviões.
const LANE: Array[Vector3] = [Vector3(16.8, D, -49), Vector3(16.2, D, -8), Vector3(11.4, D, 5.5), Vector3(11.4, D, 9.6)]
const TUG_ROUTE: Array[Vector3] = [Vector3(3.6, D, 28), Vector3(3.6, D, 1.5), Vector3(16.4, D, 1.5), Vector3(16.4, D, 28)]
const TUG_SPEED := 3.4
const HELI_STAY := 17.0

var player: Player
var jets: Array[DeckJet] = []
var helicopter: Helicopter
## Avisos para a tela: a missão liga isto ao HUD.
signal notice(text: String)

var _barrier_up := true
var _heli_t := 7.0
var _waiting: Array[Crew] = []
var _tug: Node3D
var _tug_step := 0
var _tug_speed := 0.0
var _tug_sound := AudioStreamPlayer3D.new()
var _honk := 0.0


func _ready() -> void:
	for i in 2:
		var j := DeckJet.new()
		j.traffic = self
		j.phase = DeckJet.Phase.READY if i == 0 else DeckJet.Phase.AWAY
		j.timer = 9.0 if i == 0 else 22.0
		j.waved_off.connect(notice.emit.bind("Pista ocupada: o caça arremeteu. Saia da faixa de pouso"))
		jets.append(j)
		add_child(j)
	_build_tug()
	_build_crew()
	_muster(false)


func _physics_process(delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		return
	var barrier: Node3D = (get_parent() as BaseWorld).carrier.barrier
	barrier.position.y = move_toward(barrier.position.y, 0.0 if _barrier_up else -2.2, delta * 1.1)
	_drive_tug(delta)
	_fly_helicopter(delta)


func raise_barrier(on: bool) -> void:
	_barrier_up = on


## Libera a pista e a catapulta para o caça do treino, ou as devolve aos outros.
func suspend(on: bool) -> void:
	for i in jets.size():
		jets[i]._leave()
		jets[i].timer = INF if on else 12.0 + i * 25.0
	raise_barrier(true)


## Algum caça usando a pista ou a catapulta.
func deck_busy() -> bool:
	return jets.any(func(j: DeckJet) -> bool: return j.busy())


## O jogador está no convés, dentro desta área em (x, z)?
func standing_on(area: Rect2) -> bool:
	if player == null or player.global_position.y < D - 1.0:
		return false
	return area.has_point(Vector2(player.global_position.x, player.global_position.z))


## Empurra o jogador para fora do caminho de algo que se move no convés.
func shove(what: Node3D, half: Vector2, speed: float) -> void:
	if player == null or player.global_position.y < D - 1.0:
		return
	var at := what.to_local(player.global_position)
	if absf(at.x) > half.x or absf(at.z) > half.y:
		return
	var side := signf(at.x) if at.x != 0.0 else 1.0
	var push := what.global_basis.x * side * minf(half.x - absf(at.x) + 0.05, 0.35)
	player.move_and_collide(push)
	if speed > 12.0:
		player.velocity = what.global_basis.x * side * 7.0 + Vector3.UP * 2.0
		player.add_shake(0.5)


# --- Helicóptero -------------------------------------------------------------

func _fly_helicopter(delta: float) -> void:
	_heli_t -= delta
	if _heli_t > 0.0 or helicopter:
		return
	helicopter = Helicopter.new()
	add_child(helicopter)
	helicopter.arrive(Vector3(620, 150, -260), BaseCarrier.HELIPAD, 17.0)
	helicopter.landed.connect(_on_landed)


## Quem chegou desce para as salas; quem esperava embarca.
func _on_landed() -> void:
	for i in 3:
		create_tween().tween_callback(_step_out.bind(i)).set_delay(1.0 + i * 1.1)
	for i in _waiting.size():
		var c := _waiting[i]
		create_tween().tween_callback(func() -> void:
			c.arrived.connect(func(who: Crew) -> void: who.queue_free(), CONNECT_ONE_SHOT)
			c.pace = 2.6
			c.walk([BaseCarrier.HELIPAD + Vector3(1.7, 0, 0.3)])).set_delay(5.0 + i * 1.0)
	_waiting.clear()
	create_tween().tween_callback(_take_off).set_delay(HELI_STAY)


func _step_out(i: int) -> void:
	var c := _soldier(BaseCarrier.HELIPAD + Vector3(1.7, 0, 0.3))
	c.pace = 2.2
	var path: Array[Vector3] = []
	for p in LANE:
		path.append(p + Vector3(0, 0, i * 0.4 if p.z < 0 else 0.0))
	c.walk(path)
	c.arrived.connect(func(who: Crew) -> void: who.queue_free(), CONNECT_ONE_SHOT)


func _take_off() -> void:
	helicopter.take_off()
	var gone := helicopter
	helicopter = null
	_heli_t = 42.0
	var tw := gone.create_tween()
	tw.tween_interval(9.05)
	tw.tween_callback(func() -> void:
		var from := gone.position
		var ahead := -gone.global_basis.z
		ahead.y = 0.05
		gone.create_tween().tween_method(func(t: float) -> void:
			gone.position = from + ahead * (24.0 * t + 1.4 * t * t), 0.0, 17.0, 17.0))
	tw.tween_interval(17.0)
	tw.tween_callback(gone.queue_free)
	create_tween().tween_callback(_muster.bind(true)).set_delay(12.0)


## A próxima turma se forma; `walking` a faz sair da escada, em vez de já nascer no lugar.
func _muster(walking: bool) -> void:
	for i in QUEUE.size():
		var c := _soldier(LANE[-1] + Vector3(0, 0, i * 0.8) if walking else QUEUE[i])
		c.rotation.y = 0.9
		if walking:
			c.walk([LANE[2] - Vector3(0, 0, 0.4), LANE[1], QUEUE[i]])
		_waiting.append(c)


func _soldier(at: Vector3) -> Crew:
	var c := Crew.new(Crew.KHAKI, Crew.Pose.GUARD)
	c.position = at
	add_child(c)
	return c


# --- Trator ------------------------------------------------------------------

func _build_tug() -> void:
	_tug = Node3D.new()
	_tug.position = TUG_ROUTE[0]
	add_child(_tug)
	var dark := Color(0.1, 0.1, 0.1)
	Kit.box(_tug, Vector3(1.8, 0.75, 3.0), Vector3(0, 0.75, 0), Carrier.YELLOW)
	Kit.box(_tug, Vector3(1.6, 0.5, 0.9), Vector3(0, 1.3, 0.9), Carrier.YELLOW.darkened(0.2))
	Kit.box(_tug, Vector3(1.0, 0.1, 0.3), Vector3(0, 1.3, -0.5), dark)
	for x: float in [-0.85, 0.85]:
		for z: float in [-1.0, 1.0]:
			Kit.cylinder(_tug, 0.36, 0.36, 0.25, Vector3(x, 0.36, z), dark, Vector3(0, 0, PI / 2.0), 9)
	var beacon := Kit.box(_tug, Vector3(0.2, 0.2, 0.2), Vector3(0.6, 1.65, 1.1), Color.ORANGE)
	beacon.material_override = Kit.mat(Color(1.0, 0.55, 0.1), 3.0)
	# Reboque com bombas de treino
	Kit.box(_tug, Vector3(0.12, 0.1, 1.2), Vector3(0, 0.5, 2.0), dark)
	Kit.box(_tug, Vector3(1.6, 0.16, 2.8), Vector3(0, 0.62, 3.9), Color(0.5, 0.53, 0.55))
	for x: float in [-0.75, 0.75]:
		for z: float in [3.0, 4.8]:
			Kit.cylinder(_tug, 0.26, 0.26, 0.18, Vector3(x, 0.26, z), dark, Vector3(0, 0, PI / 2.0), 9)
	for x: float in [-0.42, 0.42]:
		Kit.cylinder(_tug, 0.22, 0.22, 1.7, Vector3(x, 0.92, 3.9), Color("4d5a45"), Vector3(PI / 2.0, 0, 0), 9)
		Kit.cylinder(_tug, 0.0, 0.22, 0.45, Vector3(x, 0.92, 2.83), Color("c8a13a"), Vector3(-PI / 2.0, 0, 0), 9)
	var driver := Crew.new(Crew.BLUE, Crew.Pose.TYPE)
	driver.position = Vector3(0, 0.45, 0.35)
	_tug.add_child(driver)
	driver.collision_layer = 0
	_tug_sound.stream = Sfx.stream("engine")
	_tug_sound.bus = Settings.EFFECTS
	_tug_sound.unit_size = 3.5
	_tug_sound.max_distance = 60.0
	_tug_sound.pitch_scale = 1.3
	_tug_sound.volume_db = -8.0
	_tug.add_child(_tug_sound)
	_tug_sound.play()


## Dá voltas na casinha da escada e para diante do jogador, com uma buzinada.
func _drive_tug(delta: float) -> void:
	_honk -= delta
	var to := TUG_ROUTE[_tug_step] - _tug.position
	if to.length() < 1.2:
		_tug_step = (_tug_step + 1) % TUG_ROUTE.size()
		to = TUG_ROUTE[_tug_step] - _tug.position
	var ahead := _tug.to_local(player.global_position)
	var blocked := absf(ahead.y) < 2.0 and absf(ahead.x) < 1.7 and ahead.z < 0.0 and ahead.z > -5.5
	if blocked and _honk <= 0.0:
		_honk = 3.0
		Sfx.play_at("beep", _tug.global_position, 2.0, 50.0)
	_tug_speed = move_toward(_tug_speed, 0.0 if blocked else TUG_SPEED, delta * (9.0 if blocked else 2.0))
	_tug.rotation.y = rotate_toward(_tug.rotation.y, atan2(-to.x, -to.z), delta * 0.9 * _tug_speed / TUG_SPEED)
	_tug.position -= _tug.global_basis.z * _tug_speed * delta
	_tug_sound.pitch_scale = 0.9 + 0.5 * _tug_speed / TUG_SPEED
	shove(_tug, Vector2(1.5, 2.2), _tug_speed)


# --- Tripulação --------------------------------------------------------------

func _crew(x: float, z: float, yaw: float, vest: Color, pose: Crew.Pose) -> Crew:
	var c := Crew.new(vest, pose)
	c.position = Vector3(x, D, z)
	c.rotation.y = yaw
	add_child(c)
	return c


func _build_crew() -> void:
	# Catapulta: o de amarelo orienta o piloto, os de verde cuidam do cabo
	_crew(-13.2, -15.0, -2.4, Crew.YELLOW, Crew.Pose.SIGNAL)
	_crew(-14.0, -9.0, -PI / 2.0, Crew.GREEN, Crew.Pose.KNEEL)
	_crew(-14.6, -3.5, -PI / 2.0, Crew.WHITE, Crew.Pose.WATCH)
	# Aviões estacionados
	_crew(8.6, 41.0, -PI / 2.0, Crew.GREEN, Crew.Pose.WORK)
	_crew(16.6, 47.5, 0.9, Crew.PURPLE, Crew.Pose.KNEEL)
	_crew(8.0, 60.0, -1.2, Crew.RED, Crew.Pose.KNEEL)
	_crew(7.2, 66.5, -0.6, Crew.BLUE, Crew.Pose.STAND)
	_crew(2.0, -24.5, -PI / 2.0, Crew.GREEN, Crew.Pose.WORK)
	# Perto da entrada
	_crew(6.4, 7.4, 2.6, Crew.WHITE, Crew.Pose.STAND)
	_crew(14.5, 7.6, PI, Crew.YELLOW, Crew.Pose.WATCH)
	# Heliponto e elevador
	_crew(3.8, -50.5, -2.4, Crew.YELLOW, Crew.Pose.SIGNAL)
	_crew(16.6, 88.0, PI / 2.0, Crew.YELLOW, Crew.Pose.STAND)
	var load := _crew(15.0, 74.0, 0.0, Crew.RED, Crew.Pose.CARRY)
	load.walk([Vector3(1.8, D, 72), Vector3(1.8, D, 36), Vector3(5.5, D, 34), Vector3(1.8, D, 36), Vector3(1.8, D, 72), Vector3(15, D, 74)], true)
	var sweep := _crew(1.0, -40, 0.0, Crew.BLUE, Crew.Pose.STAND)
	sweep.walk([Vector3(0.6, D, -100), Vector3(1.6, D, -100), Vector3(1.6, D, -34), Vector3(0.6, D, -34)], true)
	var guard := _crew(18.6, 100, 0.0, Crew.KHAKI, Crew.Pose.GUARD)
	guard.walk([Vector3(18.6, D, 118), Vector3(1.5, D, 118), Vector3(1.5, D, 101), Vector3(18.6, D, 101)], true)
	guard.pace = 1.0
