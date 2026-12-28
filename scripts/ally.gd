class_name Ally
extends CharacterBody3D
## Soldado da equipe em solo: dá cobertura e corre para o helicóptero quando ele pousa.
## A equipe de resgate não sofre dano. SquadMember especializa o aliado para as missões terrestres.

signal boarded(ally: Ally)
## Chegou ao fim de `route`.
signal arrived

const RUN := 5.0
const HURRY := 6.5
const RANGE := 60.0
const HIT_CHANCE := 0.35
const DAMAGE := 34.0
const DOOR := 1.9

## Helicóptero pousado para onde correr; nulo para ficar na posição.
var ride: Chopper
## Caminho até o abrigo, onde ele entra e some; vazio para ficar na posição.
var route: Array[Vector3] = []

var _home := Vector3.ZERO
var _shot_cd := 0.0
var _burst := 0
var _face := 0.0
var _aim := 0.0
var _body: SoldierBody


func _ready() -> void:
	_equip(Enemy.Kind.SOLDIER, 0)
	_home = global_position
	_shot_cd = randf_range(0.5, 2.0)


func _equip(kind: Enemy.Kind, layer: int) -> void:
	collision_layer = layer
	collision_mask = Game.LAYER_WORLD
	floor_snap_length = 0.4
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.8
	Kit.collider(self, cap, Vector3(0, 0.9, 0))
	_body = SoldierBody.new(Color(0.35, 0.4, 0.28), Color(0.3, 0.33, 0.24), Color(0.24, 0.27, 0.2), Color(0.25, 0.5, 0.75), kind)
	add_child(_body)
	_face = rotation.y


func _physics_process(delta: float) -> void:
	if not route.is_empty():
		_retreat(delta)
		return
	var goal := _home
	if ride:
		# Entra pela porta do lado em que está.
		var side := signf(ride.to_local(global_position).x)
		goal = ride.to_global(Vector3((side if side != 0.0 else 1.0) * DOOR, 0, 0.2))
	var to := goal - global_position
	to.y = 0.0
	var dir := Vector3.ZERO
	if to.length() > 0.7:
		dir = to.normalized()
		_face = atan2(-to.x, -to.z)
		_aim = -0.55
	elif ride:
		boarded.emit(self)
		queue_free()
		return
	else:
		_cover(delta)
	_move(dir, RUN, delta)


func _retreat(delta: float) -> void:
	var to := route[0] - global_position
	to.y = 0.0
	if to.length() < 0.7:
		route.remove_at(0)
		if route.is_empty():
			arrived.emit()
			queue_free()
		return
	_face = atan2(-to.x, -to.z)
	_aim = -0.55
	_move(to.normalized(), HURRY, delta)


func _move(dir: Vector3, speed: float, delta: float) -> void:
	velocity.x = move_toward(velocity.x, dir.x * speed, 24.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, 24.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 13.0 * delta
	move_and_slide()
	rotation.y = lerp_angle(rotation.y, _face, 1.0 - exp(-9.0 * delta))
	_body.animate(Vector2(velocity.x, velocity.z).length(), _aim, delta)


## Entrega o modelo do soldado, com o equipamento, a quem o leva a bordo.
func give_body() -> SoldierBody:
	remove_child(_body)
	return _body


## Atira no inimigo mais próximo que estiver à vista.
func _cover(delta: float) -> void:
	_shot_cd -= delta
	if _shot_cd > 0.0:
		return
	var from := global_position + Vector3(0, 1.5, 0)
	var best: Enemy = null
	var best_dist := RANGE
	for e: Enemy in get_tree().get_nodes_in_group("enemies"):
		var dist := e.global_position.distance_to(global_position)
		if dist < best_dist:
			var q := PhysicsRayQueryParameters3D.create(from, e.global_position + Vector3(0, 1.3, 0), Game.LAYER_WORLD)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				best = e
				best_dist = dist
	if best == null:
		_shot_cd = 0.4
		_aim = -0.15
		return
	var target := best.global_position + Vector3(0, 1.1, 0)
	var to := target - from
	_face = atan2(-to.x, -to.z)
	_aim = atan2(to.y, Vector2(to.x, to.z).length())
	_burst -= 1
	if _burst <= 0:
		_burst = randi_range(3, 5)
		_shot_cd = randf_range(0.9, 1.8)
	else:
		_shot_cd = 0.14
	if randf() < HIT_CHANCE:
		best.take_damage(DAMAGE, global_position)
		Fx.root.impact(target, -to.normalized(), Color(0.5, 0.08, 0.06))
	else:
		target += Vector3(randfn(0, 0.6), randfn(0, 0.4), randfn(0, 0.6))
	Fx.root.tracer(_body.muzzle.global_position, target, Color(0.7, 0.9, 1.0))
	Fx.root.soldier_casing(_body.muzzle, velocity)
	Fx.root.flash(_body.muzzle.global_position)
	Sfx.play_at("enemy_shot", from, -2.0)
