class_name OpsMap
extends Control
## Mapa das missões, usado na tela e na mesa em relevo da sala de operações.
## As coordenadas vão de (0, 0) a (100, 60), com o norte para cima.

signal picked(index: int)

const SIZE := Vector2(100, 60)
const CARRIER := Vector2(48, 45)
## Terras: contornos convexos, para também virarem relevo na mesa.
const LANDS: Array[Dictionary] = [
	{"color": Color("c79a58"), "outline": [Vector2(4, 35), Vector2(15, 28), Vector2(29, 31), Vector2(35, 43), Vector2(27, 55), Vector2(9, 56)]},
	{"color": Color("8fa35a"), "outline": [Vector2(30, 7), Vector2(46, 4), Vector2(60, 9), Vector2(60, 21), Vector2(44, 27), Vector2(31, 19)]},
	{"color": Color("3f7a48"), "outline": [Vector2(65, 38), Vector2(77, 32), Vector2(93, 36), Vector2(96, 48), Vector2(82, 57), Vector2(67, 51)]},
	{"color": Color("858c92"), "outline": [Vector2(70, 7), Vector2(83, 3), Vector2(96, 9), Vector2(96, 21), Vector2(83, 27), Vector2(71, 19)]},
	{"color": Color("a99f90"), "outline": [Vector2(4, 7), Vector2(15, 3), Vector2(24, 8), Vector2(23, 19), Vector2(11, 24), Vector2(4, 17)]},
	{"color": Color("486d62"), "outline": [Vector2(33, 31), Vector2(40, 28), Vector2(46, 32), Vector2(42, 37), Vector2(36, 36)]},
]
## Lugar de cada missão, na ordem de MissionList.ALL.
const PLACES: Array[Vector2] = [Vector2(18, 42), Vector2(40, 15), Vector2(80, 45), Vector2(61, 32), Vector2(54, 17), Vector2(14, 14), Vector2(39, 32)]
## Missões previstas que ainda não existem.
const PLANNED: Array[Dictionary] = [
	{"title": "Montanha", "at": Vector2(84, 14)}]

const INK := Color(0.96, 0.93, 0.85)
const AMBER := Color(0.95, 0.65, 0.2)
const DONE := Color("57d98b")

var selected := 0
## Em trânsito o mapa mostra só a rota em curso, sem botões ou prévias.
var route_progress := -1.0
var _pins: Array[Button] = []
var _t := 0.0


static func place(index: int) -> Vector2:
	return PLACES[index] if index < PLACES.size() else Vector2(8.0 + index * 9.0, 57)


func _ready() -> void:
	clip_contents = true
	if route_progress >= 0.0:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	for i in MissionList.ALL.size():
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.tooltip_text = MissionList.ALL[i].title
		b.pressed.connect(func() -> void:
			selected = i
			picked.emit(i))
		_pins.append(b)
		add_child(b)
	resized.connect(_arrange)
	_arrange()


func _arrange() -> void:
	for i in _pins.size():
		_pins[i].size = Vector2(76, 76)
		_pins[i].position = _to_screen(place(i)) - Vector2(38, 48)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _to_screen(p: Vector2) -> Vector2:
	return p / SIZE * size


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("123545"))
	for x in range(10, 100, 10):
		draw_line(_to_screen(Vector2(x, 0)), _to_screen(Vector2(x, 60)), Color(1, 1, 1, 0.05), 1.0)
	for y in range(10, 60, 10):
		draw_line(_to_screen(Vector2(0, y)), _to_screen(Vector2(100, y)), Color(1, 1, 1, 0.05), 1.0)
	for land in LANDS:
		var mid := Vector2.ZERO
		for p: Vector2 in land.outline:
			mid += p / land.outline.size()
		# Água rasa, praia e terra: três contornos, um dentro do outro.
		for ring: Array in [[1.16, Color("1c4e60")], [1.0, Color("d9c48f")], [0.94, land.color], [0.6, land.color.lightened(0.07)]]:
			var points := PackedVector2Array()
			for p: Vector2 in land.outline:
				points.append(_to_screen(mid + (p - mid) * ring[0]))
			draw_colored_polygon(points, ring[1])
	_draw_features()
	var island := _to_screen(CARRIER)
	var goal := _to_screen(place(selected))
	draw_dashed_line(island, goal, Color(INK, 0.8), 2.5, 11.0)
	var way := route_progress if route_progress >= 0 else fposmod(_t * 0.35, 1.0)
	draw_rect(Rect2(island - Vector2(18, 24), Vector2(36, 48)), Color("7e905d"))
	draw_rect(Rect2(island + Vector2(7, -21), Vector2(6, 42)), Color("303d43"))
	for y in [-13, 1, 9]:
		draw_rect(Rect2(island + Vector2(-13, y), Vector2(13, 5)), INK)
	_draw_ship(island + Vector2(-35, 0))
	_label(island + Vector2(-10, 45), "BASE NA ILHA", 14, INK, true)
	if route_progress >= 0:
		_draw_pin(selected)
		var current := island.lerp(goal, way)
		draw_line(island, current, AMBER, 3, true)
		draw_circle(current, 10, Color(AMBER, 0.32))
		draw_circle(current, 5, INK)
		return
	draw_circle(island.lerp(goal, way), 4.5, INK)
	for p in PLANNED:
		var at := _to_screen(p.at)
		draw_arc(at, 10.0, 0.0, TAU, 24, Color(0, 0, 0, 0.5), 2.5, true)
		_label(at + Vector2(0, 28), "%s · em breve" % p.title, 15, INK, true)
	for i in _pins.size():
		_draw_pin(i)


## Desenhos simples que dizem o que há em cada terra.
func _draw_features() -> void:
	for p: Vector2 in [Vector2(78, 18), Vector2(90, 18), Vector2(84, 21), Vector2(76, 12), Vector2(91, 11)]:
		var at := _to_screen(p)
		draw_colored_polygon([at + Vector2(-17, 11), at + Vector2(0, -17), at + Vector2(17, 11)], Color("6c737a"))
		draw_colored_polygon([at + Vector2(-6, -7), at + Vector2(0, -17), at + Vector2(6, -7)], Color("e6eaec"))
	for i in 16:
		var at := _to_screen(Vector2(71 + (i * 7) % 22, 37.5 + (i * 5) % 15))
		draw_colored_polygon([at + Vector2(-7, 6), at + Vector2(0, -10), at + Vector2(7, 6)], Color("2b5a35"))
	for i in 7:
		var at := _to_screen(Vector2(9 + (i * 11) % 21, 35 + (i * 7) % 17))
		draw_arc(at, 9.0, PI * 1.1, PI * 1.9, 10, Color("9d7437"), 2.0, true)
	for i in 9:
		var tall := 8.0 + (i * 5) % 11
		draw_rect(Rect2(_to_screen(Vector2(7.5 + (i % 5) * 3.0, 9.0 + (i / 5) * 8.5)) - Vector2(5, tall), Vector2(10, tall)), Color("7d7468"))
	for i in 5:
		var at := _to_screen(Vector2(34 + i * 5.2, 9 + (i % 2) * 11))
		draw_line(at, at + Vector2(24, 0), Color("6f8242"), 2.0)
		draw_line(at + Vector2(4, 5), at + Vector2(28, 5), Color("6f8242"), 2.0)


func _draw_ship(at: Vector2) -> void:
	draw_colored_polygon([at + Vector2(-8, 24), at + Vector2(-8, -14), at + Vector2(0, -28), at + Vector2(8, -14), at + Vector2(8, 24)], Color("aeb9bf"))
	draw_line(at + Vector2(-3, 20), at + Vector2(-3, -14), Color("4b565c"), 2.0)
	draw_rect(Rect2(at + Vector2(3, -3), Vector2(5, 11)), Color("5a666d"))


func _draw_pin(i: int) -> void:
	var at := _to_screen(place(i))
	var on := i == selected
	var hot := on or (not _pins.is_empty() and (_pins[i].is_hovered() or _pins[i].has_focus()))
	var color := DONE if Progress.cleared(i) else AMBER
	if on:
		var beat := 0.5 + 0.5 * sin(_t * 4.0)
		draw_arc(at, 17.0 + beat * 5.0, 0.0, TAU, 40, Color(color, 0.9 - beat * 0.5), 2.5, true)
	var top := at - Vector2(0, 26)
	var r := 15.0 if hot else 12.0
	draw_colored_polygon([at, top + Vector2(-r * 0.75, r * 0.55), top + Vector2(r * 0.75, r * 0.55)], color.darkened(0.25))
	draw_circle(top, r + 2.0, Color(0, 0, 0, 0.45))
	draw_circle(top, r, color)
	if Progress.cleared(i):
		for k in 3:
			StarRow.paint(self, at + Vector2((k - 1) * 17.0, 35.0), 7.5, k < Progress.most_stars(i))
		draw_polyline([top + Vector2(-6, 0), top + Vector2(-1.5, 5), top + Vector2(6.5, -5)], Color("10291b"), 3.0, true)
	else:
		draw_circle(top, r * 0.35, Color("3a2408"))
	_label(at + Vector2(0, 21), MissionList.ALL[i].title.get_slice("· ", 1) if "·" in MissionList.ALL[i].title else MissionList.ALL[i].title, 17, INK, true)


func _label(at: Vector2, text: String, font_size: int, color: Color, dark: bool) -> void:
	var font := ThemeDB.fallback_font
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var from := Vector2(clampf(at.x - wide / 2.0, 4.0, size.x - wide - 4.0), at.y)
	if dark:
		draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0, 0, 0, 0.6))
	draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
