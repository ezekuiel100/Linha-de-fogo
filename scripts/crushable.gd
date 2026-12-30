class_name Crushable
extends StaticBody3D
## Algo frágil: para balas e pessoas, mas cede a um tanque ou a uma explosão.

signal crushed

## Alto tomba inteiro (árvore); baixo fica achatado (fardo, cerca).
var tall := false

var _down := false


static func make(parent: Node3D, pos: Vector3, yaw: float, is_tall: bool) -> Crushable:
	var c := Crushable.new()
	c.tall = is_tall
	c.collision_layer = Game.LAYER_WORLD
	c.collision_mask = 0
	c.position = pos
	c.rotation.y = yaw
	c.add_to_group("crushable")
	parent.add_child(c)
	return c


func crush(dir: Vector3) -> void:
	if _down:
		return
	_down = true
	collision_layer = 0
	remove_from_group("crushable")
	crushed.emit()
	Fx.root.impact(global_position + Vector3(0, 0.6, 0), Vector3.UP, World.dirt)
	Sfx.play_at("crack", global_position, 0.0)
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if tall:
		var flat := Vector3(dir.x, 0, dir.z)
		flat = flat.normalized() if flat.length() > 0.05 else Vector3.FORWARD
		var axis := Vector3.UP.cross(flat)
		var from := global_basis.get_rotation_quaternion()
		tw.tween_method(func(a: float) -> void:
			global_basis = Basis(Quaternion(axis, a) * from), 0.0, 1.5, 0.9) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		tw.tween_property(self, "scale", Vector3(1.15, 0.16, 1.15), 0.18)
