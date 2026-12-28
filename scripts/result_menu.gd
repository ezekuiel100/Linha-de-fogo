class_name ResultMenu
extends MenuScreen
## Fim da missão: o resultado e o que fazer à esquerda; a recompensa à direita.

var _title: String
var _won: bool
var _summary: String
var _stats: String
var _report: Dictionary
var _items: Array


## `report` vem de Progress.record_mission(), com as três estrelas da partida em `checks`.
func _init(title: String, won: bool, summary: String, stats: String, report: Dictionary, items: Array) -> void:
	super()
	_title = title
	_won = won
	_summary = summary
	_stats = stats
	_report = report
	_items = items


func _ready() -> void:
	_backdrop()
	_add_column(640)
	_heading(column, _title, 50, ACCENT if _won else Color("ef7a5c"))
	_label(column, _summary, 22, INK, true)
	_label(column, _stats, 18, DIM, true)
	_gap(column, 10)
	if _won:
		var texts := Secrets.star_texts(Game.mission)
		for i in texts.size():
			_star_line(column, texts[i], _report.checks[i], 20)
		_gap(column, 10)
	if _report.get("squad", []):
		_label(column, "ESQUADRÃO", 16, ACCENT)
		for entry: Dictionary in _report.squad:
			var row := _row(column)
			_label(row, Progress.Roster.NAMES[entry.id], 18, INK).custom_minimum_size.x = 150
			_label(row, "Apto" if entry.alive else "Ferido", 17, DIM).custom_minimum_size.x = 130
			_label(row, "+%d XP" % entry.xp, 18, INK).custom_minimum_size.x = 100
			var rank := "Subiu para o nível %d" if entry.promoted else "Nível %d"
			_label(row, rank % entry.level, 18, FRIEND if entry.promoted else DIM)
		_gap(column, 10)
	# Nenhum botão começa escolhido: quem ainda estivesse apertando Espaço sairia daqui sem ler.
	_actions(_items)
	var lines := _add_side(560)
	if _won:
		_reward(lines)
	else:
		_label(lines, "Sem vitória não há recompensa. Os dossiês recolhidos continuam com você.", 18, INK, true)
	_gap(lines, 10)
	if _report.ranks > 0:
		_label(lines, "PROMOÇÃO: %s  (+%s)" % [Progress.rank_title().to_upper(), Career.cash(_report.ranks * Career.PROMOTION_CASH)], 22, ACCENT)
	_rank(lines)
	if not _report.medals.is_empty():
		_gap(lines, 10)
		_label(lines, "%s  (+%s)" % ["MEDALHA CONQUISTADA" if _report.medals.size() == 1 else "MEDALHAS CONQUISTADAS",
			Career.cash(_report.medals.size() * Career.MEDAL_CASH)], 16, ACCENT)
		_label(lines, "  ·  ".join(_report.medals), 18, INK, true)


func _reward(lines: Control) -> void:
	_label(lines, "RECOMPENSA", 16, ACCENT)
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 18)
	table.add_theme_constant_override("v_separation", 3)
	lines.add_child(table)
	var rows: Array = _report.lines.map(func(line: Dictionary) -> Array: return [line.text, line.pay, INK, 17])
	rows.append(["Total", _report.pay, ACCENT, 22])
	for row: Array in rows:
		_label(table, row[0], row[3], row[2], true)
		for text: String in ["+%s XP" % Career.number(row[1].x), "+" + Career.cash(row[1].y)]:
			_label(table, text, row[3], row[2]).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
