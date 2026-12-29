class_name Hostage
extends Crew
## O civil usa a animação dos tripulantes, mas anda só pela malha de pedestres.

signal wounded
signal boarded

const BOARD_RANGE := 0.55
const PICKUP_RANGE := 4.0
const MAX_HEALTH := 100.0

var health := MAX_HEALTH
var appearance := 0
var aboard := false
var rescue: Interactable
var exit_point: Vector3
var spacing := 2.0
var _repath := 0.0
var _boarding := false
var _ties: MeshInstance3D


func _ready() -> void:
	pose = Pose.CAPTIVE
	super()
	collision_layer = Game.LAYER_CIVILIAN
	add_to_group("hostages")
	_ties = Kit.box(_torso, Vector3(0.32, 0.06, 0.1), Vector3(0, 0.23, -0.31), Color("463930"))
	_torso.rotation.x = -0.12


func _headgear() -> void:
	var hair: Color = [Color("5e3d2f"), Color("79706a"), Color("2c2021")][appearance]
	Kit.box(_head, Vector3(0.26, 0.1, 0.28), Vector3(0, 0.26, 0.01), hair)
	Kit.box(_head, Vector3(0.25, 0.16, 0.09), Vector3(0, 0.18, 0.1), hair)
	for s: int in [-1, 1]:
		Kit.box(_head, Vector3(0.036, 0.02, 0.01), Vector3(0.055 * s, 0.145, -0.126), Color("2c2021"))
		if appearance == 2:
			Kit.box(_head, Vector3(0.04, 0.29, 0.18), Vector3(s * 0.125, 0.11, 0.04), hair)
	if appearance == 0:
		Kit.box(_head, Vector3(0.12, 0.28, 0.1), Vector3(0, 0.07, 0.18), hair)
	elif appearance == 1:
		Kit.box(_head, Vector3(0.236, 0.07, 0.255), Vector3(0, 0.02, 0), hair)


func chest() -> Vector3:
	return global_position + Vector3.UP * 1.15


func take_damage(amount: float) -> void:
	if aboard or health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	if health == 0.0:
		_stand_down()
		var fall := create_tween().set_parallel()
		fall.tween_property(self, "rotation:x", PI / 2, 0.45)
		fall.tween_property(self, "position:y", 0.17, 0.45)
	wounded.emit()


func _stand_down() -> void:
	rescue.enabled = false
	remove_from_group("hostages")
	collision_layer = 0
	set_physics_process(false)


func follow() -> void:
	rescue.enabled = false
	pose = Pose.CIVILIAN
	_ties.hide()
	_torso.rotation.x = 0.0


func _advance(delta: float) -> float:
	if pose == Pose.CAPTIVE:
		return 0.0
	var near := player.global_position.distance_to(exit_point) <= PICKUP_RANGE
	var step_at := exit_point + Vector3.BACK
	if near and global_position.distance_to(step_at) <= BOARD_RANGE:
		aboard = true
		_stand_down()
		var climb := create_tween()
		climb.tween_property(self, "global_position", step_at + Vector3(0, 0.65, 0.5), 0.25)
		climb.tween_callback(hide)
		boarded.emit()
		return 0.0
	_repath -= delta
	if _repath <= 0.0 or near != _boarding:
		_repath = 0.25
		_boarding = near
		_trace(step_at if near else player.global_position, 0.0 if near else spacing)
	if route.is_empty():
		return 0.0
	var to := route[_step] - global_position
	_face = atan2(-to.x, -to.z)
	global_position += to.limit_length(pace * delta)
	if global_position.is_equal_approx(route[_step]):
		_step += 1
		if _step == route.size():
			route.clear()
	return pace


## Desconta a distância da fila ao longo da rua. Medir em linha reta deixaria
## o civil parado do outro lado de uma parede quando o jogador dobra a esquina.
func _trace(goal: Vector3, gap: float) -> void:
	goal.y = 0.0
	var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, goal, true)
	route.clear()
	_step = 0
	var length := 0.0
	for i in range(path.size() - 1, 0, -1):
		var a := path[i - 1]
		var b := path[i]
		var segment := a.distance_to(b)
		if gap < segment:
			b = b.move_toward(a, gap)
			b.y = 0.0
			route.push_front(b)
			length += segment - gap
		gap = maxf(0.0, gap - segment)
	pace = 6.4 if length > 5.0 else 3.8
