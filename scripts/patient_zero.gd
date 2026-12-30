class_name PatientZero
extends Infected
## Um só corpo durante toda a fuga. Cada ferimento grave permite um único recuo.
enum Mode { HUNT, INTERCEPT, SEARCH, RETREAT, HEAL }
const ORDERS := ["Caçando", "Cortando caminho", "Procurando", "Recuando", "Regenerando"]
const THRESHOLDS := [0.68, 0.32]
const HEAL_LIMIT := 0.13
const ROAD_CUT := Vector3(77, 0, 5)

signal ambush
signal changed(message: String)

var mode := Mode.HUNT
var retreats := 0
var tree_down := false
var _hide_at := Vector3.ZERO
var _escape_time := 0.0
var _recover_to := 0.0
var _unhurt := 0.0
var _unseen := 0.0
var _predicted := Vector3.ZERO
var _search_time := 0.0
var _intercepting := false


func _init() -> void:
	super(Stage.ZERO)
	hunter = true


func _ready() -> void:
	super()
	_last_seen = player.global_position
	_predicted = _last_seen
	_think = 0


func bullet_scale(at: Vector3) -> float:
	# A caixa luminosa acompanha o tórax inclinado durante o aviso do golpe.
	if windup > 0 or swing > 0:
		var center := body.heart.global_position
		if absf(at.y - center.y) < 0.47 and Vector2(at.x - center.x, at.z - center.z).length() < 0.85:
			return 3.5
	return 0.7


func take_damage(amount: float, from: Vector3, head := false) -> void:
	if not is_alive():
		return
	_unhurt = 0
	super(amount, from, head)
	if not is_alive():
		return
	if mode == Mode.HEAL:
		_resume_hunt()
	if mode != Mode.RETREAT and retreats < THRESHOLDS.size() and health <= LIFE[stage] * THRESHOLDS[retreats]:
		retreats += 1
		_escape_time = 8
		_recover_to = health + HEAL_LIMIT * LIFE[stage]
		_hide_at = _choose_cover()
		mode = Mode.RETREAT
		windup = 0
		swing = 0
		_think = 0
		changed.emit("Ele recuou. Mantenha contato para impedir a cura!")


func _choose_cover() -> Vector3:
	var map := get_world_3d().navigation_map
	var best := global_position
	var score := -INF
	for p: Vector3 in QuarantineWorld.HIDES:
		if p.distance_to(player.global_position) < 10:
			continue
		var at := NavigationServer3D.map_get_closest_point(map, p)
		var hidden := not _clear_line(player.camera.global_position, at + Vector3.UP * 2.0)
		var value := (42.0 if hidden else 0.0) - at.distance_to(global_position)
		value += minf(at.distance_to(player.global_position), 32) * 0.5
		if value > score:
			score = value
			best = at
	return best


func _resume_hunt() -> void:
	mode = Mode.HUNT
	_unseen = 0
	_search_time = 0
	_think = 0
	changed.emit("O Paciente Zero voltou à caça")


func _physics_process(delta: float) -> void:
	_unhurt += delta
	_unseen += delta
	_escape_time -= delta
	_search_time -= delta
	if mode == Mode.HEAL:
		if _escape_time <= 0 or health >= _recover_to or _clear_line(player.camera.global_position, global_position + Vector3.UP * 2):
			_resume_hunt()
		else:
			health = minf(_recover_to, health + LIFE[stage] * 0.037 * delta)
			body.pose(delta, stage, 0, 0, 0.64, 0)
			return
	super(delta)


func _decide() -> void:
	if mode == Mode.RETREAT:
		_sees = false
		if _escape_time <= 0:
			_resume_hunt()
		elif _unhurt > 1.15 and global_position.distance_to(player.global_position) > 10 and not _clear_line(player.camera.global_position, global_position + Vector3.UP * 2):
			mode = Mode.HEAL
			_escape_time = 3.6
			changed.emit("Ele se escondeu e está se curando")
			_seek(global_position)
			return
		else:
			_seek(_hide_at)
			return
	var distance := global_position.distance_to(player.global_position)
	var seen := distance < 64 and _clear_line(mouth(), player.chest())
	var engine := player.vehicle is PatrolVehicle and distance < 82
	if seen or engine:
		_unseen = 0
		_search_time = 0
		_last_seen = player.global_position
		var motion := player.vehicle.velocity if player.vehicle else player.velocity
		motion.y = 0
		_predicted = _last_seen + motion * clampf(distance / 9, 0.0, 2.5)
	# Antecipa a saída pela estrada ao ver a corrida até a garagem ou ouvir
	# o caminhão. Só derruba o tronco se chegar antes do veículo.
	var to_garage := seen and player.velocity.x > 2 and player.global_position.distance_to(QuarantineWorld.GARAGE) < 30
	if not tree_down and (to_garage or engine or (_intercepting and _unseen < 3.0)) and player.global_position.z < ROAD_CUT.z and player.global_position.x > 57 and distance > 6:
		_intercepting = true
		mode = Mode.INTERCEPT
		_sees = false
		_seek(ROAD_CUT)
		if global_position.distance_to(ROAD_CUT) < 2.2:
			tree_down = true
			_intercepting = false
			ambush.emit()
		return
	_intercepting = false
	if distance < 7 and seen:
		mode = Mode.HUNT
		super()
		return
	state = State.COMBAT
	_sees = seen
	if seen or engine:
		mode = Mode.INTERCEPT if distance > 13 else Mode.HUNT
		_seek(_predicted if mode == Mode.INTERCEPT else _last_seen)
	elif _unseen < 2.5:
		mode = Mode.SEARCH
		_seek(_last_seen)
	else:
		mode = Mode.SEARCH
		if _search_time <= 0:
			# Retoma o rastro em intervalos, sem se teletransportar.
			_search_time = 3.5
			_last_seen = player.global_position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		_seek(_last_seen)


func _pace() -> float:
	if _intercepting or mode == Mode.RETREAT:
		return 10.5
	if mode == Mode.INTERCEPT:
		return 8.35
	return super()
