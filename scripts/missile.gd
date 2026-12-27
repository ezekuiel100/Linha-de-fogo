class_name Missile
extends Shell
## Míssil guiado: persegue o alvo até perdê-lo de vista ou ser enganado por uma isca.

const LAUNCH_SPEED := 22.0
## Tempo sem ver o alvo até desistir.
const LOSE_TIME := 0.6

var target: Armor
var cruise := 62.0
var thrust := 45.0
## Curva máxima, em radianos por segundo: dá para escapar com uma virada na hora certa.
var turn := 1.25
## Distância em que explode ao lado do alvo.
var proximity := 4.0

var _decoy: Node3D
var _fooled := false
var _blind := 0.0
var _lost := false


static func fire_at(from: Vector3, dir: Vector3, prey: Armor, hit_damage: float, shooter: CollisionObject3D) -> Missile:
	var m := Missile.new()
	m.kind = Kind.ROCKET
	m.target = prey
	m.add_to_group("missiles")
	m._start(from, dir * LAUNCH_SPEED, hit_damage, shooter)
	m.life = 9.0
	m.scale = Vector3.ONE * 2.2
	return m


func tracking() -> bool:
	return not _lost and not _fooled


func fool(decoy: Node3D) -> void:
	if tracking():
		_fooled = true
		_decoy = decoy


func _physics_process(delta: float) -> void:
	var goal := velocity.normalized()
	if is_instance_valid(_decoy):
		goal = global_position.direction_to(_decoy.global_position)
	elif tracking() and is_instance_valid(target) and target.alive:
		var at := target.center()
		var q := PhysicsRayQueryParameters3D.create(global_position, at, Game.LAYER_SIGHT, [target.get_rid()])
		# No começo ele ainda está saindo do meio das árvores.
		if _t > 1.2 and get_world_3d().direct_space_state.intersect_ray(q):
			_blind += delta
			_lost = _blind > LOSE_TIME
		else:
			_blind = 0.0
		var time := global_position.distance_to(at) / cruise
		goal = global_position.direction_to(at + target.velocity * time * 0.7)
	var dir := velocity.normalized()
	var angle := dir.angle_to(goal)
	if angle > 0.001:
		dir = dir.slerp(goal, minf(turn * delta / angle, 1.0)).normalized()
	velocity = dir * move_toward(velocity.length(), cruise, thrust * delta)
	_face_ahead()
	super(delta)
	if is_physics_processing() and tracking() and is_instance_valid(target) and target.alive and global_position.distance_to(target.center()) < proximity:
		_land({"position": global_position, "normal": Vector3.UP, "collider": target})
