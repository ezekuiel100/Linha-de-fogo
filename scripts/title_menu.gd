class_name TitleMenu
extends MenuScreen
## Tela inicial: o menu à esquerda, a carreira no canto e um cartão para cada missão embaixo.
## O cenário aparece no resto da tela; só escurece onde há texto.

signal base_pressed
signal carrier_pressed
signal mission_chosen(index: int, night: bool)
signal store_pressed
signal records_pressed
signal options_pressed

const CARD_HEIGHT := 262.0

## Botão laranja, que leva à próxima missão da campanha.
var campaign: Button
var base: Button
var cards: HBoxContainer
## Botões de cada missão, na ordem de MissionList.ALL: {false: dia, true: noite}.
var starts: Array[Dictionary] = []


func _ready() -> void:
	_shade(Vector2.ZERO, Vector2(0.62, 1), Vector2.ZERO, Vector2.RIGHT, 0.88)
	_shade(Vector2(0, 0.5), Vector2.ONE, Vector2.DOWN, Vector2.ZERO, 0.85)
	var next := Progress.next_mission()
	_build_column(next)
	_build_career()
	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 10)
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


func _build_column(next: int) -> void:
	_add_column(430)
	var title := _heading(column, "LINHA\nDE FOGO", 76)
	title.add_theme_constant_override("line_spacing", -12)

	campaign = _button(column, "", 22, ACCENT, DARK, base_pressed.emit)
	campaign.custom_minimum_size.y = 84
	var destination: String = MissionList.ALL[next].title.trim_prefix("Operação ").split(" · ")[-1]
	campaign.text = "%s CAMPANHA\nBase na ilha  ·  %s" % ["COMEÇAR A" if Progress.clears.is_empty() else "CONTINUAR A", destination]
	base = _button(column, "Ir ao porta-aviões", 21, Color(1, 1, 1, 0.12), INK, carrier_pressed.emit)
	for item: Array in [["Equipamentos", store_pressed.emit], ["Carreira e medalhas", records_pressed.emit],
			["Opções", options_pressed.emit], ["Sair", get_tree().quit]]:
		_button(column, item[0], 20, Color(1, 1, 1, 0.0), INK, item[1])
	for b: Button in column.find_children("*", "Button", false, false):
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT


func _build_career() -> void:
	var lines := _add_side(370)
	_rank(lines)
	var row := _row(lines)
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
		margin.add_theme_constant_override("margin_" + side, 8)
	parts.add_child(margin)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 4)
	lines.mouse_filter = MOUSE_FILTER_IGNORE
	margin.add_child(lines)
	_label(lines, m.title.trim_prefix("Operação "), 19, INK)
	var row := _row(lines)
	_fill(_label(row, m.feature, 16, DIM))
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
	_label(lines, m.weather.title if only_night else "À noite: " + m.weather.title.to_lower(), 15, DIM)
