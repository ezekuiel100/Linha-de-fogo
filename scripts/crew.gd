class_name Crew
extends AnimatableBody3D
## Tripulante da base: trabalha no lugar ou percorre um caminho, e repara em quem chega perto.

signal arrived(crew: Crew)

enum Pose { STAND, SIGNAL, WORK, KNEEL, TYPE, CARRY, GUARD, WATCH, CAPTIVE, CIVILIAN }

const YELLOW := Color("e0b12c")
const GREEN := Color("4c8a4a")
const RED := Color("b33a2c")
const PURPLE := Color("6d4a93")
const BLUE := Color("35679c")
const WHITE := Color("d9dcdc")
const KHAKI := Color("6c6a4b")

const NOTICE := 4.5
const SALUTE_GAP := 25.0
const SALUTE_TIME := 1.7

var pose := Pose.STAND
## Caminho a percorrer; vazio para ficar parado.
var route: Array[Vector3] = []
var loop := true
var pace := 1.35
var player: Player

var _vest := YELLOW
var _legs: Array[Node3D] = []
var _torso := Node3D.new()
var _head := Node3D.new()
## Ombro e cotovelo, primeiro o esquerdo.
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _face := 0.0
var _step := 0
var _pause := 0.0
var _t := randf() * 10.0
var _walk_t := 0.0
var _speed := 0.0
var _salute := 0.0
var _salute_cd := randf_range(0.0, 3.0)


func _init(vest := YELLOW, what := Pose.STAND) -> void:
	_vest = vest
	pose = what


func _ready() -> void:
	# Segura o jogador, mas não as balas do campo de treinamento.
	collision_layer = Game.LAYER_LIMIT
	collision_mask = 0
	sync_to_physics = false
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	Kit.collider(self, cap, Vector3(0, 0.9, 0))
	_face = rotation.y
	_build()


func _build() -> void:
	var guard := pose == Pose.GUARD
	var skin: Color = [Color("c99570"), Color("8a5c40"), Color("dcb08c"), Color("5f3f2e")][randi() % 4]
	var pants := Color("3b4552") if not guard else Color("4b5340")
	var sleeve := _vest.darkened(0.12)
	for s: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.12, 0.86, 0)
		add_child(leg)
		Kit.box(leg, Vector3(0.18, 0.72, 0.2), Vector3(0, -0.36, 0), pants)
		Kit.box(leg, Vector3(0.19, 0.15, 0.3), Vector3(0, -0.785, -0.04), Color(0.12, 0.1, 0.09))
		_legs.append(leg)
	_torso.position.y = 0.86
	add_child(_torso)
	Kit.box(_torso, Vector3(0.44, 0.58, 0.25), Vector3(0, 0.29, 0), sleeve)
	Kit.box(_torso, Vector3(0.47, 0.42, 0.3), Vector3(0, 0.33, 0), _vest)
	Kit.box(_torso, Vector3(0.48, 0.05, 0.31), Vector3(0, 0.25, 0), Color(0.9, 0.9, 0.82) if not guard else _vest.darkened(0.3))
	Kit.box(_torso, Vector3(0.14, 0.1, 0.14), Vector3(0, 0.61, 0), skin)
	_head.position.y = 0.64
	_torso.add_child(_head)
	Kit.box(_head, Vector3(0.23, 0.27, 0.25), Vector3(0, 0.13, 0), skin)
	_headgear()
	for s: float in [-1.0, 1.0]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(s * 0.28, 0.52, 0)
		_torso.add_child(shoulder)
		Kit.box(shoulder, Vector3(0.13, 0.32, 0.14), Vector3(0, -0.14, 0), sleeve)
		var elbow := Node3D.new()
		elbow.position.y = -0.29
		shoulder.add_child(elbow)
		Kit.box(elbow, Vector3(0.115, 0.27, 0.12), Vector3(0, -0.12, 0), sleeve)
		Kit.box(elbow, Vector3(0.1, 0.1, 0.11), Vector3(0, -0.29, 0), skin if not guard else Color(0.15, 0.15, 0.15))
		_shoulders.append(shoulder)
		_elbows.append(elbow)
	match pose:
		Pose.SIGNAL:
			for e in _elbows:
				var wand := Kit.cylinder(e, 0.025, 0.03, 0.34, Vector3(0, -0.48, 0), Color(1.0, 0.45, 0.15), Vector3.ZERO, 7)
				wand.material_override = Kit.mat(Color(1.0, 0.45, 0.15), 1.6)
		Pose.CARRY:
			Kit.box(_torso, Vector3(0.5, 0.34, 0.36), Vector3(0, 0.2, -0.42), Color(0.32, 0.4, 0.26))
			Kit.box(_torso, Vector3(0.52, 0.05, 0.38), Vector3(0, 0.3, -0.42), Color(0.2, 0.26, 0.17))
		Pose.GUARD:
			Kit.box(_torso, Vector3(0.05, 0.09, 0.62), Vector3(0.02, 0.22, -0.26), Color(0.1, 0.1, 0.11), Vector3(-0.35, 0.95, 0))
			Kit.box(_torso, Vector3(0.03, 0.03, 0.26), Vector3(-0.34, 0.37, -0.49), Color(0.1, 0.1, 0.11), Vector3(-0.35, 0.95, 0))
		Pose.WATCH:
			Kit.box(_elbows[1], Vector3(0.17, 0.09, 0.12), Vector3(-0.08, -0.33, 0.03), Color(0.12, 0.13, 0.13))
		Pose.WORK, Pose.KNEEL:
			Kit.box(_elbows[1], Vector3(0.03, 0.22, 0.03), Vector3(0, -0.42, 0), Color(0.6, 0.62, 0.65))
	if pose == Pose.KNEEL:
		_legs[0].rotation.x = 1.45
		_legs[1].rotation.x = -0.35
		_legs[0].position.y = 0.52
		_legs[1].position.y = 0.72
		_torso.position.y = 0.5
		_torso.rotation.x = -0.25


func _headgear() -> void:
	Kit.box(_head, Vector3(0.27, 0.13, 0.29), Vector3(0, 0.26, 0.01), _vest)
	if pose == Pose.GUARD:
		Kit.box(_head, Vector3(0.27, 0.03, 0.1), Vector3(0, 0.2, -0.17), _vest.darkened(0.2))
	else:
		# Abafadores e óculos de quem trabalha no convés
		for s: float in [-1.0, 1.0]:
			Kit.box(_head, Vector3(0.06, 0.14, 0.12), Vector3(s * 0.14, 0.14, 0.01), Color(0.16, 0.17, 0.18))
		Kit.box(_head, Vector3(0.21, 0.07, 0.03), Vector3(0, 0.17, -0.13), Color(0.14, 0.2, 0.26))


## Manda andar por outro caminho; sem `again`, avisa ao chegar ao fim.
func walk(points: Array[Vector3], again := false) -> void:
	route = points
	loop = again
	_step = 0
	_pause = 0.0


func _physics_process(delta: float) -> void:
	if not is_visible_in_tree() and route.is_empty():
		return
	_t += delta
	_speed = move_toward(_speed, _advance(delta), delta * 6.0)
	rotation.y = lerp_angle(rotation.y, _face, 1.0 - exp(-7.0 * delta))
	if is_visible_in_tree():
		_animate(delta)


## Segue o caminho e espera quem estiver na frente. Devolve a velocidade desejada.
func _advance(delta: float) -> float:
	if route.is_empty():
		return 0.0
	if _pause > 0.0:
		_pause -= delta
		return 0.0
	var to := route[_step] - global_position
	if to.length() < 0.12:
		_step += 1
		if _step >= route.size():
			_step = 0
			if not loop:
				route = []
				arrived.emit(self)
				return 0.0
			_pause = randf_range(0.0, 2.5)
		return pace
	_face = atan2(-to.x, -to.z)
	if player and player.vehicle == null:
		var gap := player.global_position - global_position
		if gap.length() < 1.3 and gap.dot(to) > 0.0:
			return 0.0
	global_position += to.limit_length(_speed * delta)
	return pace


func _animate(delta: float) -> void:
	_walk_t += _speed * delta * 2.7
	var stride := clampf(_speed / 1.5, 0.0, 1.0)
	var swing := sin(_walk_t) * stride * 0.6
	if pose != Pose.KNEEL:
		_legs[0].rotation.x = swing
		_legs[1].rotation.x = -swing
		_torso.position.y = 0.86 + absf(cos(_walk_t)) * 0.03 * stride + sin(_t * 1.6) * 0.004

	_look(delta)
	# Cada braço: giro do ombro para a frente, abertura para o lado e dobra do cotovelo.
	var left := Vector3(-swing * 0.8, 0.06, 0.12)
	var right := Vector3(swing * 0.8, 0.06, 0.12)
	match pose:
		Pose.CAPTIVE:
			left = Vector3(0.25, -0.42, 1.25)
			right = left
		Pose.CIVILIAN:
			left.z += stride * 0.95
			right.z += stride * 0.95
		Pose.SIGNAL:
			var beat := sin(_t * 3.2)
			left = Vector3(2.5 + beat * 0.45, 0.35, 0.25)
			right = Vector3(2.5 + beat * 0.45, 0.35, 0.25)
		Pose.WORK:
			left = Vector3(1.0 + sin(_t * 2.3) * 0.12, -0.1, 0.7)
			right = Vector3(1.05 + sin(_t * 5.0) * 0.22, -0.05, 0.6 + sin(_t * 5.0) * 0.25)
		Pose.KNEEL:
			left = Vector3(1.2, -0.1, 0.5)
			right = Vector3(1.2 + sin(_t * 4.2) * 0.25, -0.05, 0.5 + sin(_t * 4.2) * 0.3)
		Pose.TYPE:
			left = Vector3(0.62, -0.12, 0.95 + sin(_t * 9.0) * 0.06)
			right = Vector3(0.62, -0.12, 0.95 + sin(_t * 11.0 + 1.0) * 0.06)
		Pose.CARRY:
			left = Vector3(0.75, 0.0, 0.7)
			right = Vector3(0.75, 0.0, 0.7)
		Pose.GUARD:
			left = Vector3(0.75, -0.35, 1.0)
			right = Vector3(0.25, 0.1, 1.15)
		Pose.WATCH:
			left = Vector3(0.1, 0.1, 0.15)
			right = Vector3(1.25, -0.25, 1.75)
	if _salute > 0.0 and pose == Pose.STAND:
		right = Vector3(1.35, 0.55, 2.25)
	_bend(0, left, delta)
	_bend(1, right, delta)


func _bend(i: int, to: Vector3, delta: float) -> void:
	var k := 1.0 - exp(-10.0 * delta)
	_shoulders[i].rotation.x = lerpf(_shoulders[i].rotation.x, to.x, k)
	_shoulders[i].rotation.z = lerpf(_shoulders[i].rotation.z, to.y * (-1.0 if i == 0 else 1.0), k)
	_elbows[i].rotation.x = lerpf(_elbows[i].rotation.x, to.z, k)


## Vira a cabeça para o jogador; quem está à toa também se vira e bate continência.
func _look(delta: float) -> void:
	var turn := 0.0
	var tilt := -0.3 if pose in [Pose.WORK, Pose.KNEEL, Pose.TYPE] else 0.0
	_salute = maxf(_salute - delta, 0.0)
	_salute_cd = maxf(_salute_cd - delta, 0.0)
	if player:
		var to := player.global_position - global_position
		if to.length() < NOTICE and absf(to.y) < 1.5:
			var angle := wrapf(atan2(-to.x, -to.z) - global_rotation.y, -PI, PI)
			if pose == Pose.STAND and route.is_empty():
				_face = atan2(-to.x, -to.z)
				if _salute_cd <= 0.0:
					_salute_cd = SALUTE_GAP
					_salute = SALUTE_TIME
			if absf(angle) < 1.7 and pose != Pose.SIGNAL:
				turn = clampf(angle, -1.1, 1.1)
				tilt = 0.0
	var k := 1.0 - exp(-6.0 * delta)
	_head.rotation.y = lerpf(_head.rotation.y, turn, k)
	_head.rotation.x = lerpf(_head.rotation.x, tilt, k)
