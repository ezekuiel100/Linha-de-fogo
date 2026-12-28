class_name BriefingMenu
extends MenuScreen
## Instruções da missão: a ordem e o que vale estrela à esquerda; as escolhas e as teclas à direita.

signal start_pressed
signal store_pressed
signal back_pressed
signal primary_chosen(index: int)

var levels: Array[Button] = []
var guns: Array[Button] = []

var _index: int
var _squad: bool


func _init(index: int, squad: bool) -> void:
	super()
	_index = index
	_squad = squad


func _ready() -> void:
	_backdrop()
	var m := MissionList.ALL[_index]
	_add_column(640)
	_label(column, "Noite  ·  " + m.weather.title if Game.night else "Dia", 20, MOON if Game.night else ACCENT)
	_label(column, m.title.to_upper(), 54, ACCENT)
	_label(column, m.text, 20, INK, true)
	_gap(column, 8)
	_tip(m.night_hint if Game.night else m.hint)
	_gap(column, 12)
	_challenges()
	_choices(m)


## Dica com uma faixa ao lado, para se separar da ordem.
func _tip(text: String) -> void:
	var tip := PanelContainer.new()
	var back := _box(SOFT)
	back.set_content_margin_all(12)
	back.content_margin_left = 16
	back.border_width_left = 4
	back.border_color = ACCENT
	tip.add_theme_stylebox_override("panel", back)
	tip.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(tip)
	_label(tip, Settings.hint(text), 18, INK, true)


## O que vale estrela e as pistas do que está escondido.
func _challenges() -> void:
	var rules := Secrets.ALL[_index]
	# Guarda-se só quantas estrelas vieram, então a contagem fica no título, e não em cada regra.
	var head := _row(column)
	head.add_theme_constant_override("separation", 14)
	_label(head, "ESTRELAS", 16, ACCENT)
	head.add_child(StarRow.new(Progress.best_stars(_index, Game.night), 3, 9.0))
	for text in Secrets.star_texts(_index):
		_label(column, "•  " + text, 18, INK, true)
	_gap(column, 10)
	_label(column, "OBJETIVOS SECRETOS", 16, ACCENT)
	for i: int in rules.secrets.size():
		var known := Progress.has_secret(_index, i)
		_star_line(column, rules.secrets[i].text if known else "???  " + rules.secrets[i].clue, known)
	_gap(column, 10)
	_label(column, "Dossiês encontrados: %d de %d" % [Progress.dossiers_in(_index), rules.dossiers.size()], 18, DIM)


func _choices(m: Dictionary) -> void:
	var lines := _add_side(640, true)
	levels = _choice(lines, "DIFICULDADE", Career.LEVELS.map(func(l: Dictionary) -> String: return l.title), Game.difficulty,
		func(i: int) -> String: return Career.LEVELS[i].about, Game.set_difficulty)
	if m.has("loadout"):
		_gap(lines, 6)
		var names := []
		var locked := []
		for i in Gun.PRIMARIES.size():
			locked.append(not Progress.owns_gun(i))
			names.append(Gun.PRIMARIES[i].title + ("\n" + Career.cash(Career.GUNS[i].price) if locked[i] else ""))
		guns = _choice(lines, "ARMA PRINCIPAL", names, Game.primary,
			func(i: int) -> String: return Gun.PRIMARIES[i].about, primary_chosen.emit, locked)
		for b in guns:
			b.custom_minimum_size.y = 56
	_gap(lines, 6)
	_controls(lines, m.controls, Game.night, _squad)
	_gap(lines, 0, true)
	var start := _button(lines, "COMEÇAR MISSÃO", 24, ACCENT, DARK, start_pressed.emit)
	start.custom_minimum_size.y = 64
	var foot := _row(lines)
	for item: Array in [["Equipamentos  ·  " + Career.cash(Progress.cash), store_pressed.emit], ["Voltar", back_pressed.emit]]:
		_button(foot, item[0], 19, SOFT, INK, item[1]).size_flags_horizontal = SIZE_EXPAND_FILL
	start.grab_focus(true)
