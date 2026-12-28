class_name Grenade
extends RigidBody3D
## Granada: quica, avisa os inimigos próximos e explode no fim do pavio.

## Um item por inimigo atingido: verdadeiro se morreu.
signal exploded(kills: Array[bool])

const FUSE := 2.6
const RADIUS := 7.0
const DAMAGE := 165.0
## Tempo até os inimigos perceberem a granada.
const NOTICE := 1.3

var _t := 0.0
var _noticed := false
var hostile := false


## Mira um pouco antes do alvo para compensar o primeiro quique.
static func throw_at(soldier: Enemy, target: Vector3) -> bool:
	var origin := soldier.mouth()
	var end := target.move_toward(soldier.global_position, 1.4) + Vector3.UP * 0.15
	var gravity := Vector3.DOWN * float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var flight := 1.65
	var launch := (end - origin) / flight - gravity * flight * 0.5
	var space := soldier.get_world_3d().direct_space_state
	var previous := origin
	for i in range(1, 17):
		var t := flight * i / 16.0
		var point := origin + launch * t + gravity * t * t * 0.5
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(previous, point, Game.LAYER_WORLD)):
			return false
		previous = point
	var g := Grenade.new()
	g.hostile = true
	g.position = origin
	g.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	g.linear_velocity = launch
	g.angular_velocity = Vector3(5, 2, 3)
	Fx.root.add_child(g)
	g.add_to_group("hostile_grenades")
	Sfx.play_at("throw", origin, 0.0)
	return true


func fuse_progress() -> float:
	return clampf(_t / FUSE, 0.0, 1.0)


func _ready() -> void:
	collision_layer = 0
	collision_mask = Game.LAYER_WORLD
	continuous_cd = true
	mass = 0.4
	angular_damp = 2.0
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.35
	physics_material_override.friction = 0.9
	contact_monitor = true
	max_contacts_reported = 1
	body_entered.connect(_on_bounce)
	var ball := SphereShape3D.new()
	ball.radius = 0.07
	Kit.collider(self, ball, Vector3.ZERO)
	build_model(self)


static func build_model(parent: Node3D) -> void:
	Kit.cylinder(parent, 0.045, 0.045, 0.1, Vector3.ZERO, Color(0.25, 0.32, 0.18), Vector3.ZERO, 7)
	Kit.cylinder(parent, 0.02, 0.03, 0.04, Vector3(0, 0.065, 0), Color(0.2, 0.2, 0.2), Vector3.ZERO, 6)
	Kit.box(parent, Vector3(0.024, 0.012, 0.067), Vector3(0, 0.086, 0.019), Color("44443e"))
	Kit.box(parent, Vector3(0.024, 0.1, 0.012), Vector3(0, 0.04, 0.052), Color("44443e"))


func _physics_process(delta: float) -> void:
	_t += delta
	if not _noticed and _t > NOTICE:
		_noticed = true
		get_tree().call_group("enemies", "flee_grenade", global_position)
	if _t >= FUSE:
		set_physics_process(false)
		var kills := Blast.at(global_position, RADIUS, 90.0 if hostile else DAMAGE)
		if not hostile:
			exploded.emit(kills)
			get_tree().call_group("grenade_targets", "grenade_blast", global_position)
		queue_free()


func _on_bounce(_body: Node) -> void:
	# Depois do primeiro toque, perde velocidade para não rolar para longe.
	linear_damp = 3.0
	angular_damp = 9.0
	if linear_velocity.length() > 1.5:
		Sfx.play_at("bounce", global_position, -4.0, 40.0)
