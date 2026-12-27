class_name Bunker
extends Armor
## Posto de comando: não atira, só aguenta tiro até desabar.


func _ready() -> void:
	max_health = 900.0
	directional = false
	super()


func center() -> Vector3:
	return global_position + Vector3(0, 2.0, 0)


## Não tem torre: só espera.
func _physics_process(_delta: float) -> void:
	pass


func fire() -> bool:
	return false


func _build() -> void:
	var wall := Color(0.52, 0.52, 0.48)
	var dark := Color(0.13, 0.13, 0.12)
	Kit.box(model, Vector3(11, 3.0, 8), Vector3(0, 1.5, 0), wall)
	Kit.box(model, Vector3(12, 0.6, 9), Vector3(0, 3.25, 0), wall.darkened(0.12))
	Kit.box(model, Vector3(6.5, 1.5, 5), Vector3(0, 4.2, 0.5), wall)
	Kit.box(model, Vector3(7.2, 0.4, 5.7), Vector3(0, 5.1, 0.5), wall.darkened(0.12))
	Kit.box(model, Vector3(5.2, 0.45, 0.1), Vector3(0, 4.35, 3.0), dark)
	Kit.box(model, Vector3(1.6, 2.2, 0.1), Vector3(0, 1.1, 4.02), dark)
	for s: float in [-1.0, 1.0]:
		Kit.box(model, Vector3(2.4, 0.5, 0.1), Vector3(s * 3.3, 1.9, 4.02), dark)
		Kit.box(model, Vector3(1.6, 2.4, 1.6), Vector3(s * 5.6, 1.2, 4.0), wall.darkened(0.2), Vector3(0, 0.3, 0))
	# Mastro com a bandeira da facção
	Kit.box(model, Vector3(0.12, 5.0, 0.12), Vector3(-2.4, 7.6, 1.5), Color(0.3, 0.3, 0.3))
	Kit.box(model, Vector3(2.2, 1.3, 0.05), Vector3(-1.25, 9.3, 1.5), Color(0.65, 0.1, 0.08))
	var shape := BoxShape3D.new()
	shape.size = Vector3(11, 3.4, 8)
	Kit.collider(self, shape, Vector3(0, 1.7, 0))
	var top := BoxShape3D.new()
	top.size = Vector3(6.5, 2.0, 5)
	Kit.collider(self, top, Vector3(0, 4.3, 0.5))


func _wreck() -> void:
	for i in 4:
		var at := global_position + Vector3(randf_range(-5, 5), randf_range(1, 4), randf_range(-4, 4))
		get_tree().create_timer(0.25 * i, false).timeout.connect(func() -> void:
			Fx.root.explosion(at, 1.3)
			Sfx.play_at("explosion", at, 6.0, 500.0))
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
	tw.tween_property(model, "scale", Vector3(1.05, 0.42, 1.05), 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(model, "rotation", Vector3(0.05, 0.0, -0.07), 1.1)
