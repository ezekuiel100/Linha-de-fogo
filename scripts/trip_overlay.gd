extends Control
## Faixa de navegação e trecho abreviado da rota, na mesma escala da mesa de operações.

const Plan := preload("res://scripts/operation_plan.gd")
const Flight := preload("res://scripts/transport_flight.gd")
const INK := Color("f6f3e8")
const AMBER := Color("f6b63e")
const DARK := Color("101a20")
const MODES := ["HELICÓPTERO", "NAVIO DE DESEMBARQUE", "AVIÃO", "LANCHA"]

var show_door_hint := false
var _door_hint: String
var _outbound: bool
var _home: bool
var _t := 0.0
var _title: String
var _vehicle: String
var _keys: String
var _standard_keys: String
var _map: OpsMap
var _flight: Flight
var _pilot_keys: String
var _shade := ColorRect.new()


func setup(plan: Plan, departing: bool, home: bool, flight: Flight) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_outbound = departing
	_home = home
	_door_hint = Settings.hint("{fire}  Atirar da porta")
	_standard_keys = Settings.hint("{camera+}  Câmera     {jump+}  Pular viagem")
	_flight = flight
	if flight:
		_standard_keys = Settings.hint("{interact+}  Pular viagem")
		_pilot_keys = Settings.hint("{move}  Voar     {jump+}  Subir     {crouch+}  Descer     {camera+}  Câmera     ") + _standard_keys
	_title = MissionList.ALL[plan.index].title.to_upper()
	_vehicle = MODES[plan.route]
	if home:
		_title = "RETORNO À ILHA"
		_vehicle = "HELICÓPTERO"
	elif plan.route == Plan.Route.FERRY:
		var cargo: String = PatrolVehicle.LABELS[plan.vehicle].to_upper()
		_vehicle = "NAVIO  /  " + cargo if departing else cargo + "  /  SUL"
	elif not departing:
		_vehicle = "HELICÓPTERO  /  OESTE"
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


func showing_map() -> bool:
	return _map != null and _map.visible


func update_route(t: float, skip_delay: float) -> void:
	_t = t
	_keys = _standard_keys
	if _flight and not _flight.complete:
		_keys = _pilot_keys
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
	if showing_map():
		draw_rect(Rect2(Vector2.ZERO, size), Color(DARK, 0.78 * _map.modulate.a))
		draw_rect(_map.get_rect().grow(2), Color(AMBER, 0.75 * _map.modulate.a), false, 2)
	draw_rect(Rect2(0, h - 110, w, 110), Color(DARK, 0.94))
	draw_rect(Rect2(0, h - 110, w * _t, 4), AMBER)
	var font := ThemeDB.fallback_font
	var phase := "PARTIDA" if _outbound else "CHEGADA"
	if _flight and not _flight.complete:
		phase = "PILOTAGEM"
		_guidance(font, Vector2(w / 2, 38))
	if showing_map():
		phase = "EM TRÂNSITO"
	draw_string(font, Vector2(52, h - 70), phase + "    /    " + _vehicle, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AMBER)
	draw_string(font, Vector2(52, h - 28), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 29, INK)
	if show_door_hint:
		draw_string(font, Vector2(480, h - 66), _door_hint, HORIZONTAL_ALIGNMENT_RIGHT, w - 532, 18, AMBER)
	draw_string(font, Vector2(480, h - (28 if show_door_hint else 44)), _keys, HORIZONTAL_ALIGNMENT_RIGHT, w - 532, 19, INK)


func _guidance(font: Font, top: Vector2) -> void:
	draw_rect(Rect2(top + Vector2(-240, 0), Vector2(480, 90)), Color(DARK, 0.9))
	draw_rect(Rect2(top + Vector2(-240, 0), Vector2(480, 3)), AMBER)
	draw_string(font, top + Vector2(-240, 37), _flight.instruction(), HORIZONTAL_ALIGNMENT_CENTER, 480, 24, INK)
	var info := "ALTURA  %02d m      /      DISTÂNCIA  %03d m" % [floori(_flight.offset.y), ceili(_flight.distance)]
	draw_string(font, top + Vector2(-240, 69), info, HORIZONTAL_ALIGNMENT_CENTER, 480, 17, AMBER)
	if _outbound:
		return
	# Indicador visto de cima, com a zona fixa no centro e o nariz para o norte.
	var center := Vector2(size.x - 144, 144)
	draw_circle(center, 91, Color(DARK, 0.86))
	draw_circle(center, 80, Color(INK, 0.35), false, 1.5, true)
	draw_circle(center, Flight.RADIUS * 3, AMBER, false, 2, true)
	var pos := center + (Vector2(_flight.offset.x, _flight.offset.z) * 3).limit_length(77)
	draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -9), pos + Vector2(7, 7),
		pos + Vector2(0, 4), pos + Vector2(-7, 7)]), INK)
