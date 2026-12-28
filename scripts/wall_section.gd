extends StaticBody3D
## Um pano de alvenaria entre pilares, um peitoril ou um trecho de ruína.

var size: Vector3
var tint: Color


func build(dimensions: Vector3, color: Color) -> void:
	size = dimensions
	tint = color
	collision_layer = Game.LAYER_WORLD | Game.LAYER_SOLID
	collision_mask = 0
	Kit.solid_box(self, size, Vector3.ZERO, tint)
	add_to_group("masonry")


## Mede até a face mais próxima, inclusive nas quinas de uma parede girada.
func exposed(origin: Vector3, reach: float) -> bool:
	var half := size * 0.5
	var nearest := to_local(origin).clamp(-half, half)
	var point := to_global(nearest)
	if point.distance_squared_to(origin) > reach * reach:
		return false
	var q := PhysicsRayQueryParameters3D.create(origin, to_global(nearest * 0.96), Game.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider == self


func collapse(origin: Vector3) -> void:
	remove_from_group("masonry")
	collision_layer = 0
	_link_opening()
	var floor_y := -position.y
	var center := global_position + Vector3.UP * maxf(0.0, floor_y + 0.4)
	Fx.root.rubble(center, origin.direction_to(center), tint, 1.15)
	Fx.root.impact(center, Vector3.UP, tint)
	# Lascas na parte inferior da viga da casa. Peitoris e ruínas não têm viga.
	if size.y > 2 and is_zero_approx(position.y - size.y / 2):
		for i in 9:
			var x := size.x * ((i + 0.5) / 9.0 - 0.5)
			var depth := 0.04 + 0.13 * absf(sin(i * 2.4 + position.x))
			Kit.box(get_parent_node_3d(), Vector3(size.x / 9.0, depth, size.z * 0.95),
				transform * Vector3(x, size.y / 2, 0), tint.darkened(0.18), Vector3(0, rotation.y, sin(i) * 0.22))
	# Restos baixos nas bordas da abertura, sem bloquear a passagem.
	for side in [-1.0, 1.0]:
		for i in 3:
			var local := Vector3(side * (size.x * 0.5 - 0.14 - i * 0.21), 0.09 + floor_y, sin(i * 4.1) * 0.22)
			Kit.box(get_parent_node_3d(), Vector3(0.27, 0.32 - i * 0.08, 0.34),
				transform * local, tint.darkened(0.08 * i), Vector3(0.1, rotation.y + i, -side * 0.25))
	queue_free()


## Liga os dois lados da brecha sem recalcular a navegação do mapa inteiro.
func _link_opening() -> void:
	var map := get_world_3d().navigation_map
	var foot := global_position - Vector3.UP * position.y
	var across := global_basis.z * 1.25
	var start := NavigationServer3D.map_get_closest_point(map, foot + across)
	var end := NavigationServer3D.map_get_closest_point(map, foot - across)
	# Se há um móvel ou outro obstáculo junto à parede, mantém a rota anterior.
	if start.distance_to(foot + across) > 0.6 or end.distance_to(foot - across) > 0.6:
		return
	var link := NavigationLink3D.new()
	var parent := get_parent_node_3d()
	link.start_position = parent.to_local(start)
	link.end_position = parent.to_local(end)
	parent.add_child(link)
