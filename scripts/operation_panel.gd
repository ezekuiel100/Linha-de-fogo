extends BasePanels
## O rascunho pode ser descartado com Esc sem mudar o plano confirmado.

signal confirmed
signal back

const Plan := preload("res://scripts/operation_plan.gd")
var draft: Plan
var _route_note: Label
var _manifest: Label
var _confirm: Button
var _pilot: CheckButton
var _vehicles: HBoxContainer
var _driver: CheckButton
var _travel_hint: Label


func _init(plan: Plan) -> void:
	super()
	draft = plan
	var m := MissionList.ALL[plan.index]
	var bg := PanelContainer.new()
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("panel", _box(BACK, 52))
	add_child(bg)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 22)
	bg.add_child(page)
	_header(page, "PLANEJAR OPERAÇÃO")
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 56)
	page.add_child(row)
	var left := _section(row)
	_photo(left, plan.index, 192)
	_heading(left, m.title.to_upper(), 30)
	_label(left, m.text, 19, INK, true)
	if not m.get("night_only", false):
		_choices(left, ["Dia", "Noite  ·  " + m.weather.title], int(plan.night),
			func(i: int) -> void: draft.night = i == 1)
	else:
		_label(left, "Só à noite  ·  " + m.weather.title, 18, NIGHT)
	_label(left, "DIFICULDADE", 16, AMBER)
	_choices(left, Career.LEVELS.map(func(level: Dictionary) -> String: return level.title),
		plan.difficulty, func(i: int) -> void: draft.difficulty = i)
	var right := _section(row)
	if plan.index == 0:
		right.add_theme_constant_override("separation", 9)
	if plan.index in [0, 1]:
		_label(right, "EQUIPE   /   Desmarque todos para ir sozinho", 18, AMBER)
		var roles := HBoxContainer.new()
		right.add_child(roles)
		for i in SquadMember.TITLES.size():
			var b := CheckButton.new()
			b.text = SquadMember.TITLES[i]
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.button_pressed = i in plan.roles
			b.toggled.connect(_toggle.bind(i))
			b.add_theme_font_size_override("font_size", 17)
			roles.add_child(b)
	if m.get("loadout", false):
		_label(right, "ARMA PRINCIPAL   /   Arsenal disponível", 18, AMBER)
		var owned := range(Gun.PRIMARIES.size()).filter(Progress.owns_gun)
		var names := owned.map(func(i: int) -> String: return Gun.PRIMARIES[i].title.capitalize())
		_choices(right, names, owned.find(plan.weapon),
			func(i: int) -> void: draft.weapon = owned[i])
		_label(right, "CARGA EXTRA", 18, AMBER)
		_choices(right, ["+1 carregador de reserva", "+2 granadas"], plan.kit,
			func(i: int) -> void: draft.kit = i as Plan.KitChoice)
	_label(right, "DESLOCAMENTO   /   185 km" if plan.index == 0 else "DESLOCAMENTO", 18, AMBER)
	if plan.index == 0:
		_choices(right, ["Helicóptero  ·  Oeste", "Navio e veículo  ·  Sul"], plan.route, _route)
		_pilot = CheckButton.new()
		_pilot.text = "Pilotar o helicóptero"
		_pilot.button_pressed = draft.pilot
		_pilot.toggled.connect(func(on: bool) -> void:
			draft.pilot = on
			_update())
		right.add_child(_pilot)
		var names := Plan.VEHICLES.map(func(kind: int) -> String: return PatrolVehicle.LABELS[kind])
		_vehicles = _choices(right, names, Plan.VEHICLES.find(plan.vehicle), func(i: int) -> void:
			draft.vehicle = Plan.VEHICLES[i]
			_update())
		_driver = CheckButton.new()
		_driver.text = "Chegar ao volante"
		_driver.button_pressed = draft.drive
		_driver.toggled.connect(func(on: bool) -> void:
			draft.drive = on
			_update())
		right.add_child(_driver)
	_route_note = _label(right, "", 19, INK, true)
	_gap(right, 0, true)
	_manifest = _label(right, "", 19, GOOD, true)
	_confirm = _button(right, "", confirmed.emit, true)
	_button(right, "Voltar ao mapa", back.emit)
	_travel_hint = _footer(page, "")
	_update()


func _section(parent: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 14)
	parent.add_child(box)
	return box


func _toggle(on: bool, role: int) -> void:
	if on:
		draft.roles.append(role)
	else:
		draft.roles.erase(role)
	_update()


func _route(i: int) -> void:
	draft.route = i as Plan.Route
	if draft.route != Plan.Route.HELI:
		_pilot.button_pressed = false
	else:
		_driver.button_pressed = false
	_update()


func _update() -> void:
	if _pilot:
		_pilot.visible = draft.route == Plan.Route.HELI
		_vehicles.visible = draft.route == Plan.Route.FERRY
		_driver.visible = _vehicles.visible
	var hint := "Confirme e siga o marcador de embarque na ilha. {camera+}  Trocar câmera     {jump+}  Pular viagem"
	if draft.pilot:
		hint = "{move}  Voar     {jump+}  Subir     {crouch+}  Descer     {camera+}  Câmera     {interact+}  Pular viagem"
	elif draft.drive:
		hint = "Após a travessia, a missão começa ao volante. {move}  Dirigir     {camera+}  Câmera     {interact+}  Sair"
	_travel_hint.text = Settings.hint(hint)
	_route_note.text = draft.note()
	var size_text := ["Você vai sozinho", "Você e 1 aliado", "Você e 2 aliados", "Você e 3 aliados"]
	_manifest.text = size_text[draft.roles.size()]
	_confirm.text = "Confirmar plano  ·  " + draft.station()
