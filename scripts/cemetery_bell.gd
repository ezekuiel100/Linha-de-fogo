class_name CemeteryBell
extends AnimatableBody3D
## O eixo do sino fica na trave. As colisões acompanham o balanço e deixam
## livre o vão sob a torre.
signal rang

const DURATION := 8.0
const COOLDOWN := 20.0
const RADIUS := 52.0
const BRONZE := Color("bf803e")
const RIM := Color("f3bc60")
const IRON := Color("312d32")

var cooldown := 0.0
var _clapper := Node3D.new()
var _glow := OmniLight3D.new()


func _ready() -> void:
	collision_layer = Game.LAYER_WORLD
	collision_mask = 0
	add_to_group("rocket_targets")
	Kit.box(self, Vector3(0.26, 0.52, 0.25), Vector3.DOWN * 0.15, IRON)
	Kit.cylinder(self, 0.28, 0.65, 0.32, Vector3.DOWN * 0.46, BRONZE, Vector3.ZERO, 16)
	Kit.cylinder(self, 0.65, 0.78, 0.96, Vector3.DOWN * 1.1, BRONZE, Vector3.ZERO, 16)
	Kit.cylinder(self, 0.78, 1.06, 0.41, Vector3.DOWN * 1.785, BRONZE, Vector3.ZERO, 16)
	Kit.cylinder(self, 1.01, 1.01, 0.06, Vector3.DOWN * 2.02, IRON, Vector3.ZERO, 16)
	for ring: Vector2 in [Vector2(0.68, 0.64), Vector2(0.81, 1.53), Vector2(1.08, 1.98)]:
		var band := Kit.cylinder(self, ring.x, ring.x, 0.09, Vector3.DOWN * ring.y, RIM, Vector3.ZERO, 16)
		band.material_override = Kit.mat(RIM, 0.65)
	for section: Vector3 in [Vector3(0.72, 1.21, 0.965), Vector3(0.96, 0.48, 1.81)]:
		var shape := CylinderShape3D.new()
		shape.radius = section.x
		shape.height = section.y
		Kit.collider(self, shape, Vector3.DOWN * section.z)
	add_child(_clapper)
	_clapper.position.y = -0.8
	Kit.cylinder(_clapper, 0.08, 0.08, 1.46, Vector3.DOWN * 0.73, IRON)
	Kit.cylinder(_clapper, 0.2, 0.15, 0.34, Vector3.DOWN * 1.48, RIM)
	_glow.position.y = -2.35
	_glow.light_color = RIM
	_glow.omni_range = 8
	_glow.light_energy = 0
	add_child(_glow)
	set_physics_process(false)


func rocket_blast(_at: Vector3, collider: Object) -> void:
	if collider == self:
		strike()


func strike() -> void:
	if cooldown > 0:
		return
	cooldown = COOLDOWN
	set_physics_process(true)
	Sfx.play_at("zm_bell", global_position, 5, 115)
	rang.emit()


func _physics_process(delta: float) -> void:
	cooldown = maxf(0, cooldown - delta)
	var t := COOLDOWN - cooldown
	var decay := maxf(0, 1.0 - t / DURATION) * exp(-0.24 * t)
	rotation.z = sin(t * 4.25) * 0.47 * decay
	_clapper.rotation.z = -sin(t * 5.2) * 0.54 * decay
	_glow.light_energy = decay * (3.2 + 1.6 * cos(t * 8.5))
	if cooldown == 0:
		set_physics_process(false)
