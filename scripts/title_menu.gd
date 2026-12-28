class_name TitleMenu
extends Control
## Tela inicial: o menu à esquerda, a carreira no canto e um cartão para cada missão embaixo.
## O cenário aparece no resto da tela; só escurece onde há texto.

signal base_pressed
signal mission_chosen(index: int, night: bool)
signal store_pressed
signal records_pressed
signal options_pressed

const INK := Hud.INK
const ACCENT := Hud.ACCENT
const DIM := Color(0.78, 0.75, 0.68)
const DARK := Color(0.1, 0.07, 0.03)
const MOON := Color("bde1ff")
const PANEL := Color(0.055, 0.07, 0.08, 0.86)
const SHADE := Color(0.04, 0.055, 0.065)
const MARGIN := 56.0
const CARD_HEIGHT := 262.0

## Botão laranja, que leva à próxima missão da campanha.
var campaign: Button
var base: Button
## Coluna do menu e fileira de cartões, que não podem se encostar.
var column: VBoxContainer
var cards: HBoxContainer
## Botões de cada missão, na ordem de MissionList.ALL: {false: dia, true: noite}.
var starts: Array[Dictionary] = []


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	_shade(Vector2.ZERO, Vector2(0.62, 1), Vector2.ZERO, Vector2.RIGHT, 0.88)
	_shade(Vector2(0, 0.5), Vector2.ONE, Vector2.DOWN, Vector2.ZERO, 0.85)
	var next := Progress.next_mission()
	_build_column(next)
	_build_career()
	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 16)
	cards.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	cards.offset_left = MARGIN
	cards.offset_right = -MARGIN
	cards.offset_top = -CARD_HEIGHT - 40.0
	cards.offset_bottom = -40.0
	add_child(cards)
	for i in MissionList.ALL.size():
		_card(i, i == next)
	# Dá para usar as setas e o Enter; o contorno só aparece quando o teclado é usado.
	campaign.grab_focus(true)


## Faixa escura que some aos poucos, do ponto `from` ao ponto `to` dela.
func _shade(top_left: Vector2, bottom_right: Vector2, from: Vector2, to: Vector2, strength: float) -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(SHADE, strength))
	gradient.set_color(1, Color(SHADE, 0.0))
	# Sem este ponto, o fim da faixa vira uma linha visível no céu.
	gradient.add_point(0.6, Color(SHADE, strength * 0.25))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = from
	texture.fill_to = to
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.anchor_left = top_left.x
	rect.anchor_top = top_left.y
	rect.anchor_right = bottom_right.x
	rect.anchor_bottom = bottom_right.y
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(rect)


func _build_column(next: int) -> void:
	column = VBoxContainer.new()
	column.position = Vector2(MARGIN, 44)
	column.custom_minimum_size.x = 430
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	var title := _label(column, "LINHA\nDE FOGO", 76, ACCENT)
	title.add_theme_constant_override("line_spacing", -26)

	campaign = _button(column, "", 22, ACCENT, DARK, func() -> void:
		mission_chosen.emit(next, MissionList.ALL[next].get("night_only", false)))
	campaign.custom_minimum_size.y = 84
	campaign.text = "%s CAMPANHA\n%s" % ["COMEÇAR A" if Progress.clears.is_empty() else "CONTINUAR A", MissionList.ALL[next].title]
	base = _button(column, "Entrar no porta-aviões", 21, Color(1, 1, 1, 0.12), INK, base_pressed.emit)
	for item: Array in [["Equipamentos", store_pressed.emit], ["Carreira e medalhas", records_pressed.emit],
			["Opções", options_pressed.emit], ["Sair", get_tree().quit]]:
		_button(column, item[0], 20, Color(1, 1, 1, 0.0), INK, item[1])
	for b: Button in column.find_children("*", "Button", false, false):
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT


func _build_career() -> void:
	var panel := PanelContainer.new()
	var back := _box(PANEL)
	back.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", back)
	panel.set_anchors_preset(PRESET_TOP_RIGHT)
	panel.offset_left = -MARGIN - 370.0
	panel.offset_right = -MARGIN
	# Abaixo do contador de FPS e do aviso de progresso salvo.
	panel.offset_top = 72
	add_child(panel)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 6)
	panel.add_child(lines)

	var at := Progress.rank()
	var top := at == Career.RANKS.size() - 1
	var row := _row(lines)
	_fill(_label(row, Progress.rank_title(), 22, INK))
	_label(row, "%s XP" % Career.number(Progress.xp), 20, INK)
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = 1.0 if top else Career.rank_share(Progress.xp)
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.add_theme_stylebox_override("background", _box(Color(1, 1, 1, 0.16)))
	bar.add_theme_stylebox_override("fill", _box(ACCENT))
	lines.add_child(bar)
	if not top:
		_label(lines, "Faltam %s XP para %s" % [Career.number(Career.RANKS[at + 1].xp - Progress.xp), Career.RANKS[at + 1].title], 16, DIM)
	row = _row(lines)
	_fill(_label(row, Career.cash(Progress.cash), 20, INK))
	row.add_child(StarRow.new(1, 1))
	_label(row, "%d de %d" % [Progress.star_count(), Secrets.star_total()], 20, INK)


func _card(index: int, next: bool) -> void:
	var m := MissionList.ALL[index]
	var only_night: bool = m.get("night_only", false)
	var card := PanelContainer.new()
	var back := _box(PANEL)
	back.set_border_width_all(2)
	back.border_color = ACCENT if next else Color(1, 1, 1, 0.14)
	back.set_content_margin_all(2)
	card.add_theme_stylebox_override("panel", back)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	# Todos com a mesma largura, seja qual for o texto.
	card.custom_minimum_size.x = 1
	cards.add_child(card)
	# Fica atrás de tudo: os cliques fora de Dia e Noite caem nele. No teclado, bastam os dois.
	var whole := _button(card, "", 18, Color(1, 1, 1, 0.0), INK, mission_chosen.emit.bind(index, only_night))
	whole.focus_mode = FOCUS_NONE
	whole.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var parts := VBoxContainer.new()
	parts.mouse_filter = MOUSE_FILTER_IGNORE
	parts.add_theme_constant_override("separation", 0)
	card.add_child(parts)

	var picture := TextureRect.new()
	picture.texture = load("res://images/missions/%d.jpg" % index)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.size_flags_vertical = SIZE_EXPAND_FILL
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	parts.add_child(picture)
	whole.mouse_entered.connect(picture.set_modulate.bind(Color(1.25, 1.25, 1.25)))
	whole.mouse_exited.connect(picture.set_modulate.bind(Color.WHITE))
	if next:
		var tag := _label(picture, "Próxima", 15, DARK)
		var paper := _box(ACCENT)
		paper.content_margin_left = 8
		paper.content_margin_right = 8
		tag.add_theme_stylebox_override("normal", paper)
		tag.position = Vector2(8, 8)

	var margin := MarginContainer.new()
	margin.mouse_filter = MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8 if side in ["top", "bottom"] else 12)
	parts.add_child(margin)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 4)
	lines.mouse_filter = MOUSE_FILTER_IGNORE
	margin.add_child(lines)
	_label(lines, m.title, 20, INK)
	var row := _row(lines)
	_fill(_label(row, m.feature, 17, DIM))
	row.add_child(StarRow.new(Progress.most_stars(index), 3, 8.0))
	row = _row(lines)
	var buttons := {}
	for night: bool in [false, true]:
		if only_night and not night:
			continue
		var b := _button(row, ("Só à noite" if only_night else "Noite") if night else "Dia", 18, Color(1, 1, 1, 0.12),
			MOON if night else ACCENT, mission_chosen.emit.bind(index, night))
		b.custom_minimum_size.y = 38
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		buttons[night] = b
	starts.append(buttons)
	_label(lines, "À noite: " + m.weather.title.to_lower(), 15, DIM)


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row


func _fill(l: Label) -> void:
	l.size_flags_horizontal = SIZE_EXPAND_FILL


func _label(parent: Control, text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(4)
	return box


## Clareia sob o mouse e ganha contorno quando escolhido pelo teclado.
func _button(parent: Control, text: String, font_size: int, color: Color, ink: Color, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 44
	b.add_theme_font_size_override("font_size", font_size)
	for state: String in ["", "_hover", "_pressed", "_hover_pressed", "_focus"]:
		b.add_theme_color_override("font%s_color" % state, ink)
	var solid := color.a == 1.0
	var tints := {"normal": color, "hover": color.lightened(0.25) if solid else Color(1, 1, 1, color.a + 0.16),
		"pressed": color.darkened(0.15) if solid else Color(1, 1, 1, color.a + 0.06)}
	for state: String in tints:
		var back := _box(tints[state])
		back.content_margin_left = 16
		back.content_margin_right = 16
		b.add_theme_stylebox_override(state, back)
	var ring := _box(Color.WHITE)
	ring.draw_center = false
	ring.set_border_width_all(2)
	ring.border_color = Color.WHITE
	b.add_theme_stylebox_override("focus", ring)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
