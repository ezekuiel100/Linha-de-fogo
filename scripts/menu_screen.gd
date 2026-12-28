class_name MenuScreen
extends Control
## Base dos menus sobre o jogo parado: a coluna à esquerda, um painel à direita e as peças que todos usam.
## O cenário aparece no resto da tela; só escurece onde há texto.

## Letra de estêncil dos títulos. O resto usa a fonte padrão, mais fácil de ler em tamanho pequeno.
const TITLE_FONT := "res://fonts/BlackOpsOne-Regular.ttf"
const INK := Hud.INK
const ACCENT := Hud.ACCENT
const FRIEND := Hud.FRIEND
const DIM := Color(0.78, 0.75, 0.68)
const DARK := Color(0.1, 0.07, 0.03)
const MOON := Color("bde1ff")
const PANEL := Color(0.055, 0.07, 0.08, 0.86)
const SHADE := Color(0.04, 0.055, 0.065)
const SOFT := Color(1, 1, 1, 0.12)
const MARGIN := 56.0
const TOP := 44.0
## Abaixo do contador de FPS e do aviso de progresso salvo.
const SIDE_TOP := 72.0
const BOTTOM := 40.0

var column: VBoxContainer
var side: PanelContainer


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


## Até onde o conteúdo desce, para os testes conferirem se cabe na tela, que tem 900.
func tall() -> float:
	var low := TOP + column.get_combined_minimum_size().y
	if side:
		low = maxf(low, SIDE_TOP + side.get_combined_minimum_size().y)
	return low + BOTTOM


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


## Escurece um pouco a tela toda, e mais à esquerda, para a leitura de textos longos.
func _backdrop() -> void:
	var veil := ColorRect.new()
	veil.color = Color(SHADE, 0.45)
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veil)
	_shade(Vector2.ZERO, Vector2(0.85, 1), Vector2.ZERO, Vector2.RIGHT, 0.9)


func _add_column(wide: float) -> void:
	column = VBoxContainer.new()
	column.position = Vector2(MARGIN, TOP)
	column.custom_minimum_size.x = wide
	column.add_theme_constant_override("separation", 4)
	add_child(column)


## Painel no canto direito; devolve a coluna de dentro. Com `full`, vai até o fim da tela.
func _add_side(wide: float, full := false) -> VBoxContainer:
	side = PanelContainer.new()
	var back := _box(PANEL)
	back.set_content_margin_all(20)
	side.add_theme_stylebox_override("panel", back)
	side.set_anchors_preset(PRESET_RIGHT_WIDE if full else PRESET_TOP_RIGHT)
	side.offset_left = -MARGIN - wide
	side.offset_right = -MARGIN
	side.offset_top = SIDE_TOP
	if full:
		side.offset_bottom = -BOTTOM
	add_child(side)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 6)
	side.add_child(lines)
	return lines


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row


func _gap(parent: Control, high: float, grow := false) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = high
	c.mouse_filter = MOUSE_FILTER_IGNORE
	if grow:
		c.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(c)


func _fill(l: Label) -> Label:
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l


func _label(parent: Control, text: String, font_size: int, color: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_fill(l)
	parent.add_child(l)
	return l


func _heading(parent: Control, text: String, font_size: int, color := ACCENT) -> Label:
	var l := _label(parent, text, font_size, color)
	l.add_theme_font_override("font", load(TITLE_FONT))
	return l


## Nome à esquerda e valor à direita.
func _fact(parent: Control, title: String, value: String) -> void:
	var row := _row(parent)
	_fill(_label(row, title, 18, DIM))
	_label(row, value, 18, INK)


## Estrela, cheia ou vazia, seguida do que ela pede.
func _star_line(parent: Control, text: String, won: bool, font_size := 18) -> void:
	var row := _row(parent)
	row.add_child(StarRow.new(1 if won else 0, 1, font_size * 0.55))
	_label(row, text, font_size, INK, true)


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


## Lista de ações na coluna: a primeira em laranja, a segunda com fundo e as outras só com o texto.
## Cada item é [texto, ação].
func _actions(items: Array) -> Array[Button]:
	var made: Array[Button] = []
	for i in items.size():
		var b := _button(column, items[i][0], 22 if i == 0 else 20, ACCENT if i == 0 else (SOFT if i == 1 else Color(1, 1, 1, 0.0)),
			DARK if i == 0 else INK, items[i][1])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if i == 0:
			b.custom_minimum_size.y = 60
		# Não ocupa a coluna toda, que nestas telas é larga por causa dos textos.
		b.custom_minimum_size.x = 430
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		made.append(b)
	return made


## Linha de botões em que um fica marcado, com a descrição dele embaixo.
func _choice(parent: Control, title: String, names: Array, current: int, describe: Callable, action: Callable, locked := []) -> Array[Button]:
	_label(parent, title, 16, ACCENT)
	var row := _row(parent)
	row.add_theme_constant_override("separation", 6)
	var about := _label(parent, describe.call(current), 16, DIM, true)
	var group := ButtonGroup.new()
	var made: Array[Button] = []
	for i in names.size():
		var b := _button(row, names[i], 16, SOFT, INK, func() -> void:
			about.text = describe.call(i)
			action.call(i))
		b.disabled = i < locked.size() and locked[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		# Todos com a mesma largura.
		b.custom_minimum_size.x = 1
		for state: String in ["normal", "hover", "pressed"]:
			var back: StyleBoxFlat = b.get_theme_stylebox(state)
			back.content_margin_left = 4
			back.content_margin_right = 4
		for state: String in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, _box(ACCENT))
			b.add_theme_color_override("font_%s_color" % state, DARK)
		b.add_theme_stylebox_override("disabled", _box(Color(1, 1, 1, 0.05)))
		b.add_theme_color_override("font_disabled_color", Color(DIM, 0.6))
		made.append(b)
	return made


## Teclas em duas colunas. `text` é o de MissionList, com 6 espaços entre as ações e 2 depois de cada tecla.
func _controls(parent: Control, text: String, night: bool, squad: bool) -> void:
	_label(parent, "CONTROLES", 16, ACCENT)
	if night:
		text += "      {night_vision}  visão noturna"
	_keys(parent, text, INK)
	if squad:
		_label(parent, "ESQUADRÃO", 16, FRIEND)
		_keys(parent, "{squad_follow}  seguir      {squad_hold}  defender      {squad_attack+}  atacar      {squad_quiet}  silêncio", FRIEND)


func _keys(parent: Control, text: String, color: Color) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	parent.add_child(grid)
	for part: String in Settings.hint(text.replace("\n", "      ")).split("      ", false):
		var words := part.strip_edges().split("  ", false, 1)
		var cell := _row(grid)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		# Largura fixa, para as ações ficarem alinhadas logo depois das teclas.
		_label(cell, words[0], 16, color).custom_minimum_size.x = 92
		_fill(_label(cell, words[1].strip_edges(), 16, DIM))


## Patente, experiência e o caminho até a próxima.
func _rank(parent: Control) -> void:
	var at := Progress.rank()
	var top := at == Career.RANKS.size() - 1
	var row := _row(parent)
	_fill(_label(row, Progress.rank_title(), 22, INK))
	_label(row, "%s XP" % Career.number(Progress.xp), 20, INK)
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = 1.0 if top else Career.rank_share(Progress.xp)
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", _box(Color(1, 1, 1, 0.16)))
	bar.add_theme_stylebox_override("fill", _box(ACCENT))
	parent.add_child(bar)
	if not top:
		_label(parent, "Faltam %s XP para %s" % [Career.number(Career.RANKS[at + 1].xp - Progress.xp), Career.RANKS[at + 1].title], 16, DIM)
