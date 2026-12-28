class_name StarRow
extends Control
## Fileira de estrelas: as conquistadas em dourado, as outras só no contorno.

const GOLD := Color("f2c14e")
const EMPTY := Color(1, 1, 1, 0.16)

var filled := 0
var total := 3
var radius := 9.0


func _init(won: int, count := 3, r := 9.0) -> void:
	filled = won
	total = count
	radius = r
	custom_minimum_size = Vector2(count * r * 2.3, r * 2.2)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	for i in total:
		paint(self, Vector2(radius * (1.15 + i * 2.3), size.y / 2.0), radius, i < filled)


static func paint(canvas: CanvasItem, at: Vector2, r: float, on: bool) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (r if i % 2 == 0 else r * 0.45))
	canvas.draw_colored_polygon(points, GOLD if on else EMPTY)
