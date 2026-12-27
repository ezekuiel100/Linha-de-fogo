class_name Ship
extends Armor
## Navio de guerra inimigo. Os canhões, o radar e os mísseis dele são peças à parte, montadas no convés.

const DECK := 5.0
const LENGTH := 96.0
const FLAKS: Array[Vector3] = [Vector3(0, DECK, -31), Vector3(0, DECK, 38)]
const SAM := Vector3(0, DECK, 25)
const RADAR := Vector3(0, DECK, 12)

var parts: Array[Armor] = []


func _ready() -> void:
	max_health = 1700.0
	directional = false
	bulletproof = false
	super()
	collision_layer = Game.LAYER_WORLD | Game.LAYER_SOLID | Game.LAYER_VEHICLE
	collision_mask = 0


func center() -> Vector3:
	return global_position + Vector3(0, 7.0, 0)


func fire() -> bool:
	return false


func _physics_process(_delta: float) -> void:
	pass


## Explode em sequência, aderna e afunda levando o que estava no convés.
func _destroy() -> void:
	alive = false
	remove_from_group("armor")
	set_physics_process(false)
	for p in parts:
		if is_instance_valid(p) and p.alive:
			p.take_damage(99999.0, global_position)
	destroyed.emit(self)
	for i in 6:
		create_tween().tween_callback(func() -> void:
			var at := to_global(Vector3(randf_range(-4, 4), DECK + 2.0, randf_range(-38, 38)))
			Fx.root.explosion(at, 2.0)
			Sfx.play_at("explosion", at, 12.0, 2500.0)).set_delay(i * 0.3)
	Fx.root.smoke_column(global_position + Vector3(0, 6, 0), Color(0.15, 0.14, 0.14), 2.4, 70)
	for p in parts:
		if is_instance_valid(p):
			p.reparent(self)
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
	tw.tween_property(self, "rotation:z", 0.5, 9.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "position:y", -22.0, 14.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _build() -> void:
	var paint := Color(0.36, 0.38, 0.4)
	var dark := Color(0.2, 0.21, 0.23)
	var glass := Color(0.12, 0.17, 0.21)
	var red := Color(0.65, 0.1, 0.08)
	var rings: Array[PackedVector3Array] = []
	for r: Array in [[-50.0, 0.8, 0.2, 2.2], [-34.0, 5.0, 2.6, 0.6], [-10.0, 6.8, 5.0, 0.0], [34.0, 6.8, 5.2, 0.0], [46.0, 6.0, 4.6, 0.0]]:
		rings.append(PackedVector3Array([Vector3(r[1], 4.0 + r[3], r[0]), Vector3(-r[1], 4.0 + r[3], r[0]), Vector3(-r[2], -4.0, r[0]), Vector3(r[2], -4.0, r[0])]))
	Kit.loft(model, rings, Vector3(0, DECK - 4.0, 0), paint)
	Kit.box(model, Vector3(9.5, 4.5, 24), Vector3(0, DECK + 2.2, -9), paint.lightened(0.06))
	Kit.box(model, Vector3(8.0, 3.6, 11), Vector3(0, DECK + 6.0, -13), paint.lightened(0.06))
	Kit.box(model, Vector3(8.3, 1.1, 11.3), Vector3(0, DECK + 6.6, -13), glass)
	Kit.box(model, Vector3(9.0, 0.35, 12), Vector3(0, DECK + 7.9, -13), dark)
	Kit.box(model, Vector3(3.4, 4.2, 5), Vector3(0, DECK + 6.2, -1.5), dark, Vector3(-0.15, 0, 0))
	Kit.box(model, Vector3(3.6, 0.6, 5.2), Vector3(0, DECK + 7.4, -1.7), red, Vector3(-0.15, 0, 0))
	Kit.cylinder(model, 0.2, 0.45, 9, Vector3(0, DECK + 12, -12), dark)
	for i in 3:
		Kit.box(model, Vector3(4.6 - i, 0.2, 0.2), Vector3(0, DECK + 11.0 + i * 2.0, -12), dark)
	var hull := BoxShape3D.new()
	hull.size = Vector3(12.5, 9, 78)
	Kit.collider(self, hull, Vector3(0, DECK - 4.5, 4))
	var bow := BoxShape3D.new()
	bow.size = Vector3(6, 9, 16)
	Kit.collider(self, bow, Vector3(0, DECK - 4.0, -42))
	var house := BoxShape3D.new()
	house.size = Vector3(9.5, 8, 24)
	Kit.collider(self, house, Vector3(0, DECK + 4.0, -9))
