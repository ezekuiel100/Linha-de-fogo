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
	Kit.cylinder(self, 0.045, 0.045, 0.1, Vector3.ZERO, Color(0.25, 0.32, 0.18), Vector3.ZERO, 7)
	Kit.cylinder(self, 0.02, 0.03, 0.04, Vector3(0, 0.065, 0), Color(0.2, 0.2, 0.2), Vector3.ZERO, 6)


func _physics_process(delta: float) -> void:
	_t += delta
	if not _noticed and _t > NOTICE:
		_noticed = true
		get_tree().call_group("enemies", "flee_grenade", global_position)
	if _t >= FUSE:
		set_physics_process(false)
		exploded.emit(Blast.at(global_position, RADIUS, DAMAGE))
		queue_free()


func _on_bounce(_body: Node) -> void:
	# Depois do primeiro toque, perde velocidade para não rolar para longe.
	linear_damp = 3.0
	angular_damp = 9.0
	if linear_velocity.length() > 1.5:
		Sfx.play_at("bounce", global_position, -4.0, 40.0)
