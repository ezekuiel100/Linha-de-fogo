class_name BasePanels
extends Control
## Telas da base: bancada, loja, mapa das missões, carreira e fichas dos veículos.
## Cada uma ocupa a tela inteira por cima do jogo parado; Esc ou "Fechar" volta para a base.

signal closed
signal weapon_changed(index: int)
signal part_changed(index: int)
signal mission_chosen(index: int, night: bool)

const INK := Color(0.96, 0.93, 0.85)
const AMBER := Color(0.95, 0.65, 0.2)
const DIM := Color(0.68, 0.7, 0.7)
const BACK := Color(0.055, 0.07, 0.078, 0.95)
const NIGHT := Color("bde1ff")
const GOOD := Color("57d98b")
const BAD := Color("ef7a5c")
const DARK_TEXT := Color(0.1, 0.07, 0.03)

var _column: VBoxContainer
var _weapon := 0
## Peça escolhida na bancada que ainda não foi comprada: [encaixe, posição].
var _wish := []


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


static func bench(index: int) -> BasePanels:
	var p := BasePanels.new()
	p._weapon = index
	p._side_panel(580)
	p._column.add_theme_constant_override("separation", 7)
	p._fill_bench()
	return p


static func card(info: Dictionary) -> BasePanels:
	var p := BasePanels.new()
	p._side_panel(560)
	p._fill_card(info)
	return p


static func missions(selected := -1) -> BasePanels:
	var p := BasePanels.new()
	p._fill_map(selected)
	return p


static func store() -> BasePanels:
	var p := BasePanels.new()
	p._fill_store()
	return p


static func records() -> BasePanels:
	var p := BasePanels.new()
	p._fill_records()
	return p


# --- Peças da interface ------------------------------------------------------

func _box(color: Color, margin := 28.0, radius := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_content_margin_all(margin)
	s.set_corner_radius_all(radius)
	return s


## Coluna à direita; o resto da tela mostra o objeto na câmera da base.
func _side_panel(wide: float) -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -wide
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.add_theme_stylebox_override("panel", _box(BACK, 34))
	add_child(panel)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 10)
	panel.add_child(_column)


func _label(parent: Control, text: String, font_size: int, color := INK, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l


func _heading(parent: Control, text: String, font_size: int) -> Label:
	var l := _label(parent, text, font_size, AMBER)
	l.add_theme_font_override("font", load(MenuScreen.TITLE_FONT))
	return l


func _gap(parent: Control, tall: float, grow := false) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = tall
	if grow:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(c)


func _button(parent: Control, text: String, action: Callable, strong := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 50
	b.add_theme_font_size_override("font_size", 20)
	_plain_look(b)
	if strong:
		for state: String in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, _box(AMBER.lightened(0.15) if state == "hover" else AMBER, 8, 3))
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, DARK_TEXT)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _close_button(parent: Control) -> void:
	_button(parent, "Fechar  [Esc]", closed.emit)


## Título da tela cheia, com a patente e o dinheiro à direita.
func _header(page: Control, title: String) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 30)
	page.add_child(top)
	_heading(top, title, 36).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(top, Progress.rank_title(), 24)
	_label(top, Career.cash(Progress.cash), 30, GOOD)


## Rodapé da tela cheia: uma explicação à esquerda e o botão de fechar à direita.
func _footer(page: Control, text: String) -> Label:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 30)
	page.add_child(foot)
	var hint := _label(foot, text, 17, DIM, true)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_button(foot)
	foot.get_child(-1).custom_minimum_size.x = 300
	return hint


## Foto da missão, a mesma do cartão da tela inicial.
func _photo(parent: Control, mission: int, tall: float) -> void:
	var picture := TextureRect.new()
	picture.texture = load("res://images/missions/%d.jpg" % mission)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.custom_minimum_size.y = tall
	parent.add_child(picture)


## Fundo claro o bastante para o botão aparecer sobre o painel escuro.
func _plain_look(b: Button) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, _box(Color(1, 1, 1, 0.17 if state == "hover" else 0.09), 6, 3))
	var ring := _box(Color.TRANSPARENT, 6, 3)
	ring.set_border_width_all(2)
	ring.border_color = Color(INK, 0.7)
	b.add_theme_stylebox_override("focus", ring)


## Linha de opções em que uma fica marcada.
func _choices(parent: Control, titles: Array, current: int, action: Callable, font_size := 17) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var group := ButtonGroup.new()
	for i in titles.size():
		var b := Button.new()
		b.text = titles[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.custom_minimum_size.y = 40
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", font_size)
		_plain_look(b)
		for state: String in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, _box(AMBER, 6, 3))
			b.add_theme_color_override("font_%s_color" % state, DARK_TEXT)
		b.pressed.connect(action.bind(i))
		row.add_child(b)
	return row


## Barra com nome e valor. `was` marca o valor sem as peças.
func _bar(parent: Control, title: String, text: String, value: float, color := INK, was := -1.0) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var name_label := _label(row, title, 17, DIM)
	name_label.custom_minimum_size.x = 150
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(120, 22)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.draw.connect(func() -> void:
		var area := Rect2(0, 7, bar.size.x, 9)
		bar.draw_rect(area, Color(1, 1, 1, 0.1))
		bar.draw_rect(Rect2(area.position, Vector2(area.size.x * value, area.size.y)), color)
		if was >= 0.0:
			bar.draw_rect(Rect2(area.size.x * was - 1.5, 3, 3, 17), Color(INK, 0.75)))
	row.add_child(bar)
	var number := _label(row, text, 18, color)
	number.custom_minimum_size.x = 76
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


# --- Bancada -----------------------------------------------------------------

func _fill_bench() -> void:
	_clear(_column)
	var top := HBoxContainer.new()
	_column.add_child(top)
	_heading(top, "BANCADA", 34).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(top, Career.cash(Progress.cash), 26, GOOD)
	_label(_column, "As peças valem no treino e nas missões. O $ marca o que falta comprar.", 14, DIM, true)
	_choices(_column, range(Gun.PRIMARIES.size()).map(func(i: int) -> String:
		return Gun.PRIMARIES[i].title + ("" if Progress.owns_gun(i) else " $")), _weapon, func(i: int) -> void:
		_weapon = i
		_wish = []
		weapon_changed.emit(i)
		_fill_bench.call_deferred(), 14)
	_gap(_column, 2)
	var mods: Dictionary = Game.mods.get(_weapon, {}).duplicate()
	if not _wish.is_empty():
		mods[_wish[0]] = _wish[1]
	for slot: String in GunMods.FITS[_weapon]:
		var data: Dictionary = GunMods.SLOTS[slot]
		var now := GunMods.chosen(mods, slot)
		_label(_column, data.title.to_upper(), 15, AMBER)
		_choices(_column, range(data.parts.size()).map(func(i: int) -> String:
			return data.parts[i].title + ("" if Progress.owns_part(_weapon, slot, i) else " $")), now, _pick_part.bind(slot), 15)
		_label(_column, data.parts[now].about, 15, DIM, true)
	_gap(_column, 0, true)
	var fitted := Gun._stock(_weapon)
	GunMods.fit(fitted, _weapon, mods)
	var stock := Gun._stock(_weapon)
	var before := GunMods.bars(stock)
	var after := GunMods.bars(fitted)
	for i in after.size():
		var color := INK
		if not is_equal_approx(after[i].value, before[i].value):
			# Nas duas primeiras barras, mais é melhor; nas outras, menos.
			color = GOOD if (after[i].value > before[i].value) == (i < 2) else BAD
		_bar(_column, after[i].title, after[i].text, after[i].value, color, before[i].value)
	fitted.free()
	stock.free()
	_gap(_column, 4)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	_column.add_child(foot)
	_bench_offer(foot)
	_close_button(foot)
	foot.get_child(-1).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _pick_part(part: int, slot: String) -> void:
	if Progress.owns_gun(_weapon) and Progress.owns_part(_weapon, slot, part):
		_wish = []
		_fit_part(slot, part)
	else:
		# Só mostra como ficaria, até a compra.
		_wish = [slot, part]
	_fill_bench.call_deferred()


func _fit_part(slot: String, part: int) -> void:
	Game.set_mod(_weapon, slot, part)
	Sfx.play("swap", -4.0)
	part_changed.emit(_weapon)


## Botão de compra da arma ou da peça em vista, quando há o que comprar.
func _bench_offer(foot: Control) -> void:
	var id := Career.gun_id(_weapon)
	var title: String = Gun.PRIMARIES[_weapon].title
	var price: int = Career.GUNS[_weapon].price
	var min_rank: int = Career.GUNS[_weapon].rank
	if Progress.owns_gun(_weapon):
		if _wish.is_empty():
			return
		id = Career.part_id(_weapon, _wish[0], _wish[1])
		title = GunMods.SLOTS[_wish[0]].parts[_wish[1]].title
		price = Career.PARTS[_wish[0]][_wish[1]]
		min_rank = 0
	var b := _offer(foot, title, id, price, min_rank, func() -> void:
		# A peça comprada já sai montada; a arma, sem as peças que faltam.
		if Progress.owns_gun(_weapon) and not _wish.is_empty() and Progress.owns_part(_weapon, _wish[0], _wish[1]):
			_fit_part(_wish[0], _wish[1])
			_wish = []
		else:
			part_changed.emit(_weapon)
		_fill_bench.call_deferred())
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Botão "Comprar", que fica apagado e diz o motivo quando não dá.
func _offer(parent: Control, title: String, id: String, price: int, min_rank: int, bought: Callable) -> Button:
	var block := Progress.buy_block(price, min_rank)
	var b := _button(parent, block if block != "" else "Comprar%s  ·  %s" % [" " + title if title != "" else "", Career.cash(price)],
		func() -> void:
			if Progress.buy(id, price, min_rank):
				Sfx.play("done", -6.0, 0.0)
				bought.call(), block == "")
	b.disabled = block != ""
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("disabled", _box(Color(1, 1, 1, 0.05), 6, 3))
	b.add_theme_color_override("font_disabled_color", DIM)
	return b


# --- Loja --------------------------------------------------------------------

func _fill_store() -> void:
	_clear(self)
	var back := PanelContainer.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_theme_stylebox_override("panel", _box(BACK, 40))
	add_child(back)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	back.add_child(page)
	_header(page, "EQUIPAMENTOS")
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 40)
	page.add_child(row)
	var guns := _store_column(row, "ARMAS PRINCIPAIS")
	for i in Gun.PRIMARIES.size():
		var info := Gun.PRIMARIES[i]
		var cell := _store_item(guns, info.title, info.about)
		if Progress.owns_gun(i):
			_owned(cell, "Sua")
		else:
			_offer(cell, "", Career.gun_id(i), Career.GUNS[i].price, Career.GUNS[i].rank, _fill_store.call_deferred)
	var gear := _store_column(row, "EQUIPAMENTO PERMANENTE")
	for item in Career.GEAR:
		var cell := _store_item(gear, item.title, item.about)
		if Progress.has_gear(item.id):
			_owned(cell, "Em uso")
		else:
			_offer(cell, "", item.id, item.price, item.rank, _fill_store.call_deferred)
	_footer(page, "O dinheiro vem das missões, dos dossiês, das medalhas e das promoções. As peças de cada arma ficam na bancada do arsenal.")


func _owned(cell: Control, text: String) -> void:
	_label(cell, "✓  " + text, 18, GOOD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _store_column(row: Control, title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.custom_minimum_size.x = 700
	column.add_theme_constant_override("separation", 9)
	row.add_child(column)
	_label(column, title, 18, AMBER)
	return column


## Cartão com nome e descrição; devolve a linha, para pôr o preço à direita.
func _store_item(column: Control, title: String, about: String) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size.y = 92
	card.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.06), 12, 4))
	column.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)
	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	_label(text, title, 22)
	_label(text, about, 16, DIM, true)
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.custom_minimum_size.x = 225
	row.add_child(side)
	return side


# --- Ficha do veículo --------------------------------------------------------

func _fill_card(info: Dictionary) -> void:
	var numbers := Hangar.numbers(info)
	_label(_column, "FICHA TÉCNICA", 16, DIM)
	_heading(_column, info.name.to_upper(), 36)
	_label(_column, info.about, 19, INK, true)
	_gap(_column, 8)
	_bar(_column, "Velocidade", "%d km/h" % roundi(numbers.x), sqrt(numbers.x / Hangar.TOP_SPEED))
	_bar(_column, "Resistência", str(int(numbers.y)), numbers.y / Hangar.TOP_HEALTH)
	_gap(_column, 8)
	_label(_column, "ARMAMENTO", 15, AMBER)
	_label(_column, info.arms, 19, INK, true)
	_label(_column, "ONDE USAR", 15, AMBER)
	_label(_column, "Missão: " + info.where, 19)
	_label(_column, "CONTROLES", 15, AMBER)
	for line: String in Hangar.controls(info).split("\n"):
		for part in line.split("      ", false):
			_label(_column, part, 16, DIM)
	_gap(_column, 0, true)
	_close_button(_column)


# --- Mapa das missões --------------------------------------------------------

func _fill_map(selected: int) -> void:
	var back := PanelContainer.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_theme_stylebox_override("panel", _box(BACK, 40))
	add_child(back)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	back.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	row.add_child(left)
	_heading(left, "SALA DE OPERAÇÕES", 36)
	_label(left, "Escolha um ponto do mapa. Verde: missão já cumprida.", 17, DIM)
	var frame := AspectRatioContainer.new()
	frame.ratio = OpsMap.SIZE.x / OpsMap.SIZE.y
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.alignment_vertical = AspectRatioContainer.ALIGNMENT_BEGIN
	left.add_child(frame)
	var map := OpsMap.new()
	frame.add_child(map)
	_column = VBoxContainer.new()
	_column.custom_minimum_size.x = 440
	_column.add_theme_constant_override("separation", 12)
	row.add_child(_column)
	map.selected = selected if selected >= 0 else Progress.next_mission()
	map.picked.connect(func(i: int) -> void:
		_fill_order.call_deferred(i))
	_fill_order(map.selected)


func _fill_order(i: int) -> void:
	_clear(_column)
	var m := MissionList.ALL[i]
	_label(_column, m.title, 30, AMBER, true)
	_label(_column, m.feature, 18, DIM)
	_label(_column, m.text, 19, INK, true)
	_gap(_column, 4)
	_label(_column, "MELHOR RESULTADO", 15, AMBER)
	var only_night: bool = m.get("night_only", false)
	for night: bool in ([true] if only_night else [false, true]):
		var line := HBoxContainer.new()
		_column.add_child(line)
		var title := _label(line, "Noite" if night else "Dia", 18, NIGHT if night else INK)
		title.custom_minimum_size.x = 90
		var best := Progress.best_time(i, night)
		var result := _label(line, Career.clock(best) if best > 0.0 else "ainda não cumprida", 18, GOOD if best > 0.0 else DIM)
		if best <= 0.0:
			continue
		result.custom_minimum_size.x = 80
		line.add_child(StarRow.new(Progress.best_stars(i, night)))
		if Progress.best_level(i, night) >= 0:
			_label(line, "   " + Career.LEVELS[Progress.best_level(i, night)].title, 17, DIM)
	var rules := Secrets.ALL[i]
	_label(_column, "PARA AS TRÊS ESTRELAS", 15, AMBER)
	var stars := Secrets.star_texts(i)
	_label(_column, "%s\n%s" % [stars[1], stars[2]], 17, INK, true)
	var found := range(rules.secrets.size()).filter(func(k: int) -> bool: return Progress.has_secret(i, k)).size()
	_label(_column, "Segredos: %d de %d     Dossiês: %d de %d" % [found, rules.secrets.size(), Progress.dossiers_in(i), rules.dossiers.size()], 17, DIM)
	if m.has("loadout"):
		_label(_column, "ARMA PRINCIPAL", 15, AMBER)
		_label(_column, "%s. Troque durante o planejamento." % Gun.PRIMARIES[Game.primary].title, 18, INK, true)
	_gap(_column, 0, true)
	if not only_night:
		_button(_column, "Planejar de dia", mission_chosen.emit.bind(i, false), true)
	_button(_column, "Planejar à noite  ·  " + m.weather.title, mission_chosen.emit.bind(i, true), only_night)
	_close_button(_column)


# --- Carreira, medalhas e arquivo --------------------------------------------

const TABS := ["Carreira", "Medalhas", "Segredos e dossiês", "Esquadrão"]


func _fill_records(tab := 0) -> void:
	_clear(self)
	var back := PanelContainer.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_theme_stylebox_override("panel", _box(BACK, 40))
	add_child(back)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	back.add_child(page)
	_header(page, "CARREIRA")
	_choices(page, TABS, tab, func(i: int) -> void: _fill_records.call_deferred(i), 20)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 50)
	page.add_child(body)
	match tab:
		0:
			_fill_career(body)
		1:
			_fill_medals(body)
		2:
			_fill_archive(body)
		3:
			_fill_roster(body)
	_footer(page, ["Repetir uma missão sempre rende, e as dificuldades altas rendem mais.",
		"Cada medalha rende %s." % Career.cash(Career.MEDAL_CASH),
		"Os dossiês valem na hora, mesmo que a missão fracasse depois.",
		"Cada vitória rende %d XP por soldado e mais %d XP a quem terminar de pé. Feridos voltam na próxima missão." % [
			Progress.Roster.WIN_XP, Progress.Roster.SURVIVAL_XP]][tab])


func _fill_roster(body: Control) -> void:
	body.add_theme_constant_override("separation", 24)
	var thresholds: Array = Progress.Roster.THRESHOLDS
	for role in Progress.Roster.BY_ROLE.size():
		var group := VBoxContainer.new()
		group.size_flags_horizontal = SIZE_EXPAND_FILL
		group.add_theme_constant_override("separation", 16)
		body.add_child(group)
		_heading(group, SquadMember.TITLES[role].to_upper(), 26)
		for id: String in Progress.Roster.BY_ROLE[role]:
			var record: Dictionary = Progress.roster.records[id]
			var level := Progress.roster.level(id)
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.06), 20, 4))
			group.add_child(card)
			var lines := VBoxContainer.new()
			lines.add_theme_constant_override("separation", 7)
			card.add_child(lines)
			var heading := HBoxContainer.new()
			lines.add_child(heading)
			_label(heading, Progress.Roster.NAMES[id], 25).size_flags_horizontal = SIZE_EXPAND_FILL
			_label(heading, "Nível %d" % level, 21, AMBER)
			var gear := Progress.roster.gear[id]
			_label(lines, SquadMember.specialty(role, level, gear), 21, GOOD)
			var next := "Nível máximo"
			var share := 1.0
			if level < thresholds.size():
				var start: int = thresholds[level - 1]
				share = float(record.xp - start) / (thresholds[level] - start)
				next = "Faltam %d XP" % (thresholds[level] - record.xp)
			_bar(lines, next, "%d XP" % record.xp, share, AMBER)
			if level < thresholds.size():
				_label(lines, "Nível %d  ·  %s" % [level + 1, SquadMember.specialty(role, level + 1, gear)], 17, DIM)
			else:
				_label(lines, "Treinamento completo", 17, DIM)
			var item: Dictionary = Progress.Roster.GEAR[gear]
			var loadout := _label(lines, "Carga  ·  " + item.title, 17, NIGHT)
			loadout.mouse_filter = MOUSE_FILTER_STOP
			loadout.tooltip_text = item.about
			_label(lines, "Missões  %d     Vitórias  %d     Baixas  %d" % [record.missions, record.wins, record.down], 17)


func _fill_career(body: Control) -> void:
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 5)
	body.add_child(left)
	var at := Progress.rank()
	_label(left, Career.RANKS[at].title.to_upper(), 34, AMBER)
	_label(left, "%s XP     %s     %d de %d estrelas" % [Career.number(Progress.xp), Career.cash(Progress.cash),
		Progress.star_count(), Secrets.star_total()], 20)
	_gap(left, 6)
	for i in range(Career.RANKS.size() - 1, -1, -1):
		var share := 1.0 if i < at else (Career.rank_share(Progress.xp) if i == at else 0.0)
		_bar(left, Career.RANKS[i].title, Career.number(Career.RANKS[i].xp), share, AMBER if i == at else (GOOD if i < at else DIM))
	_gap(left, 4)
	_label(left, "A barra da patente atual mostra o caminho até a próxima.", 16, DIM, true)

	_column = VBoxContainer.new()
	_column.custom_minimum_size.x = 480
	_column.add_theme_constant_override("separation", 9)
	body.add_child(_column)
	_label(_column, "ESTATÍSTICAS", 34, AMBER)
	var s := Progress.stats
	var minutes := int(s.time) / 60
	var played: int = s.won + s.lost
	for line: Array in [
			["Missões cumpridas", str(s.won)], ["Missões fracassadas", str(s.lost)],
			["Aproveitamento", "%d%%" % roundi(100.0 * s.won / played) if played > 0 else "sem partidas"],
			["Tempo em missão", "%d h %02d min" % [minutes / 60, minutes % 60] if minutes >= 60 else "%d min" % minutes],
			["Inimigos abatidos", str(s.kills)], ["Tiros na cabeça", str(s.headshots)],
			["Veículos e canhões", str(s.wrecks)],
			["Precisão a pé", "%d%%" % roundi(Progress.accuracy() * 100.0) if s.shots > 0 else "sem tiros"],
			["Recorde do treino", "%d pontos" % Progress.range_best],
			["Provas de veículos com ouro", "%d de %d" % [Progress.golds(), Career.TRIALS.size()]]]:
		var item := HBoxContainer.new()
		_column.add_child(item)
		_label(item, line[0], 19, DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(item, line[1], 19)
		var rule := ColorRect.new()
		rule.color = Color(1, 1, 1, 0.08)
		rule.custom_minimum_size.y = 1
		_column.add_child(rule)


func _fill_medals(body: Control) -> void:
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	body.add_child(left)
	_label(left, "%d de %d medalhas" % [Progress.medals_won(), Progress.MEDALS.size()], 20, AMBER)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	left.add_child(grid)
	for medal in Progress.MEDALS:
		grid.add_child(_medal(medal))


## Uma coluna por missão: segredos em cima, dossiês embaixo. O que falta mostra só a pista.
func _fill_archive(body: Control) -> void:
	body.add_theme_constant_override("separation", 10)
	for m in MissionList.ALL.size():
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.custom_minimum_size.x = 188
		column.add_theme_constant_override("separation", 2)
		body.add_child(column)
		_photo(column, m, 60)
		_label(column, MissionList.ALL[m].title.trim_prefix("Operação "), 19, AMBER)
		for i: int in Secrets.ALL[m].secrets.size():
			var item: Dictionary = Secrets.ALL[m].secrets[i]
			var done := Progress.has_secret(m, i)
			_label(column, "Segredo: " + (item.title if done else "???"), 17, GOOD if done else INK, true)
			_label(column, item.text if done else item.clue, 14, DIM, true)
		_gap(column, 8)
		for i: int in Secrets.ALL[m].dossiers.size():
			var item: Dictionary = Secrets.ALL[m].dossiers[i]
			var found := Progress.has_dossier(m, i)
			_label(column, "Dossiê: " + (item.title if found else "???"), 17, GOOD if found else INK, true)
			_label(column, item.text if found else "Pista: " + item.clue, 14, DIM, true)


func _medal(medal: Dictionary) -> Control:
	var won := Progress.has_medal(medal)
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.09 if won else 0.035), 14, 4))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	cell.add_child(row)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(50, 94)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.draw.connect(func() -> void:
		var ribbon: Color = medal.ribbon if won else Color("37434a")
		icon.draw_colored_polygon([Vector2(9, 0), Vector2(41, 0), Vector2(41, 40), Vector2(25, 52), Vector2(9, 40)], ribbon)
		icon.draw_rect(Rect2(21, 0, 8, 44), INK if won else Color("47545c"))
		icon.draw_circle(Vector2(25, 70), 22, Color("8a6420") if won else Color("262f34"))
		icon.draw_circle(Vector2(25, 70), 19, Color("e6b84a") if won else Color("303b41"))
		var star := PackedVector2Array()
		for i in 10:
			star.append(Vector2(25, 70) + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (13.0 if i % 2 == 0 else 5.5))
		icon.draw_colored_polygon(star, Color("8a6420") if won else Color("47545c")))
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	_label(text, medal.name, 20, INK if won else DIM, true)
	_label(text, medal.text, 15, DIM, true)
	var goal := Progress.goal(medal)
	if won:
		_label(text, "Conquistada", 15, GOOD)
	elif goal > 1:
		_label(text, "%d de %d" % [Progress.count(medal), goal], 15, AMBER)
	return cell
