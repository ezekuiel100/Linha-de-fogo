extends Control
## Faixa de navegação e trecho abreviado da rota, na mesma escala da mesa de operações.

const Plan := preload("res://scripts/operation_plan.gd")
const INK := Color("f6f3e8")
const AMBER := Color("f6b63e")
const DARK := Color("101a20")
const MODES := ["HELICÓPTERO", "NAVIO DE DESEMBARQUE", "AVIÃO", "LANCHA"]

var _outbound: bool
var _home: bool
var _t := 0.0
var _title: String
var _vehicle: String
var _keys: String
var _standard_keys: String
var _map: OpsMap
var _shade := ColorRect.new()


func setup(plan: Plan, departing: bool, home: bool) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_outbound = departing
	_home = home
	_standard_keys = Settings.hint("{camera+}  Câmera     {jump+}  Pular viagem")
	_title = MissionList.ALL[plan.index].title.to_upper()
	_vehicle = MODES[plan.route]
	if home:
		_title = "RETORNO À ILHA"
		_vehicle = "HELICÓPTERO"
	elif not departing:
		_vehicle = "CAMINHÃO  /  SUL" if plan.route == Plan.Route.TRUCK else "HELICÓPTERO  /  OESTE"
	if _outbound or _home:
		_map = OpsMap.new()
		_map.selected = plan.index
		_map.route_progress = 1.0 if home else 0.0
		add_child(_map)
		_map.size = Vector2(800, 480)
		_map.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	_shade.color = Color.BLACK
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_shade.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_shade)


func update_route(t: float, alternate: bool, skip_delay: float) -> void:
	_t = t
	_keys = _standard_keys
	if alternate and _vehicle.begins_with("HELICÓPTERO"):
		_keys = "Mouse  Olhar em volta      " + _keys
	if _map:
		_map.route_progress = 1.0 - smoothstep(0.06, 0.29, t) if _home else smoothstep(0.65, 0.92, t)
		_map.modulate.a = 1.0 - smoothstep(0.29, 0.36, t) if _home else smoothstep(0.57, 0.67, t)
		_map.visible = _map.modulate.a > 0
	_shade.modulate.a = smoothstep(0.93, 1.0, t) if _outbound else 1.0 - smoothstep(0, 0.09, t)
	if skip_delay > 0:
		_shade.modulate.a = maxf(_shade.modulate.a, smoothstep(0, 0.1, skip_delay))
	queue_redraw()


func _draw() -> void:
	var h := size.y
	var w := size.x
	if _map and _map.visible:
		draw_rect(Rect2(Vector2.ZERO, size), Color(DARK, 0.78 * _map.modulate.a))
		draw_rect(_map.get_rect().grow(2), Color(AMBER, 0.75 * _map.modulate.a), false, 2)
	draw_rect(Rect2(0, h - 110, w, 110), Color(DARK, 0.94))
	draw_rect(Rect2(0, h - 110, w * _t, 4), AMBER)
	var font := ThemeDB.fallback_font
	var phase := "PARTIDA" if _outbound else "CHEGADA"
	if _map and _map.visible:
		phase = "EM TRÂNSITO"
	draw_string(font, Vector2(52, h - 70), phase + "    /    " + _vehicle, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AMBER)
	draw_string(font, Vector2(52, h - 28), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 29, INK)
	draw_string(font, Vector2(w - 810, h - 44), _keys, HORIZONTAL_ALIGNMENT_RIGHT, 758, 19, INK)
