class_name Radar
extends Armor
## Radar inimigo: guia os mísseis do local. Sem ele, os lançadores ficam cegos.

const DISH_HEIGHT := 9.5


func _ready() -> void:
	max_health = 520.0
	directional = false
	bulletproof = false
	soft = true
	super()


func center() -> Vector3:
	return global_position + Vector3(0, 5.0, 0)


## De onde ele enxerga: acima das árvores.
func dish() -> Vector3:
	return global_position + Vector3(0, DISH_HEIGHT + 2.2, 0)


func _physics_process(delta: float) -> void:
	turret.rotation.y = fposmod(turret.rotation.y + delta * 1.1, TAU)


func fire() -> bool:
	return false


func _build() -> void:
	var steel := Color(0.42, 0.43, 0.4)
	var dark := Color(0.2, 0.21, 0.2)
	Kit.box(model, Vector3(3.4, 1.6, 2.6), Vector3(0, 0.8, 0), Color(0.38, 0.4, 0.32))
	Kit.box(model, Vector3(0.9, 1.3, 0.06), Vector3(-0.7, 0.75, 1.32), dark)
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.9, 0.9]:
			Kit.box(model, Vector3(0.16, 8.0, 0.16), Vector3(x * 0.85, 5.4, z * 0.85), steel, Vector3(-z * 0.045, 0, x * 0.045))
	for i in 4:
		for side in 4:
			var yaw := side * PI / 2.0
			Kit.box(model, Vector3(2.1 - i * 0.18, 0.08, 0.08),
				Basis(Vector3.UP, yaw) * Vector3(0, 2.6 + i * 1.8, 0.88 - i * 0.09), steel, Vector3(0, yaw, 0.7 if (i + side) % 2 == 0 else -0.7))
	turret.position = Vector3(0, DISH_HEIGHT, 0)
	Kit.cylinder(turret, 0.35, 0.45, 0.5, Vector3(0, 0.1, 0), dark)
	Kit.box(turret, Vector3(0.25, 1.4, 0.25), Vector3(0, 0.9, 0.15), dark)
	# Antena: grade larga, levemente curva
	for i in 5:
		var x := (i - 2) * 1.15
		var paint := Color(0.72, 0.16, 0.12) if i % 2 == 0 else Color(0.86, 0.84, 0.78)
		Kit.box(turret, Vector3(1.17, 2.1, 0.1), Vector3(x, 1.7, -0.45 + (i - 2) * (i - 2) * 0.1), paint,
			Vector3(0.12, (i - 2) * 0.13, 0))
	Kit.box(turret, Vector3(5.4, 0.14, 0.2), Vector3(0, 1.7, 0.0), dark)
	Kit.box(turret, Vector3(0.12, 0.12, 1.3), Vector3(0, 1.3, -1.0), dark)
	Kit.box(turret, Vector3(0.3, 0.3, 0.3), Vector3(0, 1.35, -1.7), Color(0.65, 0.1, 0.08))
	var lamp := Kit.box(turret, Vector3(0.3, 0.3, 0.3), Vector3(0, 2.95, -0.2), Color.RED)
	lamp.material_override = Kit.mat(Color(1.0, 0.15, 0.08), 5.0)
	var base := BoxShape3D.new()
	base.size = Vector3(3.4, 1.6, 2.6)
	Kit.collider(self, base, Vector3(0, 0.8, 0))
	var mast := BoxShape3D.new()
	mast.size = Vector3(1.9, 8.0, 1.9)
	Kit.collider(self, mast, Vector3(0, 5.6, 0))
	var top := CylinderShape3D.new()
	top.radius = 2.6
	top.height = 2.0
	Kit.collider(self, top, Vector3(0, DISH_HEIGHT + 1.7, 0))


func _wreck() -> void:
	var at := dish()
	Fx.root.explosion(at, 1.0)
	collision_layer = Game.LAYER_WORLD | Game.LAYER_SOLID
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(model, "rotation", Vector3(0.0, 0.0, 1.45), 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# A torre deitada não pode continuar barrando tiros no ar.
	for c in get_children():
		if c is CollisionShape3D and c.position.y > 2.0:
			c.disabled = true
