class_name TrainingPanel
extends BasePanels
## Escolha do treino de veículos: um exercício, a prova cronometrada ou o treino livre.

signal chosen(kind: VehicleTraining.Kind, mode: VehicleTraining.Mode, drill: int)

const TINTS: Array[Color] = [Color("f3c64b"), Color("c9d2d6"), Color("cf8b55")]

var _kind := VehicleTraining.Kind.TANK


func _init(kind := VehicleTraining.Kind.TANK) -> void:
	super()
	_kind = kind
	_fill()


func _fill() -> void:
	_clear(self)
	var course := VehicleTraining.COURSES[_kind]
	var back := PanelContainer.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_theme_stylebox_override("panel", _box(BACK, 40))
	add_child(back)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	back.add_child(page)
	_heading(page, "TREINAMENTO DE VEÍCULOS", 36)
	_choices(page, VehicleTraining.COURSES.map(func(c: Dictionary) -> String: return c.title), _kind, func(i: int) -> void:
		_kind = i as VehicleTraining.Kind
		_fill.call_deferred(), 20)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 40)
	page.add_child(row)
	_exercises(row, course)
	_trial(row, course)
	_footer(page, "O treinamento é opcional: quem já sabe pilotar pode ir direto para as missões. A munição não acaba, e o veículo é refeito se for destruído.")


func _exercises(row: Control, course: Dictionary) -> void:
	var list := _store_column(row, "EXERCÍCIOS")
	for i: int in course.drills.size():
		var drill: Dictionary = course.drills[i]
		var done := "%s_%s" % [course.id, drill.id] in Progress.lessons
		var cell := _store_item(list, "%d.  %s" % [i + 1, drill.title], drill.text)
		if done:
			_owned(cell, "Concluído")
		_button(cell, "Repetir" if done else "Treinar", chosen.emit.bind(_kind, VehicleTraining.Mode.LESSON, i), i == 0 and not done)


func _trial(row: Control, course: Dictionary) -> void:
	var side := _store_column(row, "PROVA CRONOMETRADA")
	side.custom_minimum_size.x = 520
	_label(side, "Todos os exercícios em seguida. O relógio começa quando você se move, e cada erro soma segundos.", 17, DIM, true)
	var times: Array = Career.TRIALS[course.id]
	var best: float = Progress.trials.get(course.id, 0.0)
	var won := Career.grade(course.id, best)
	for i in times.size():
		var line := HBoxContainer.new()
		side.add_child(line)
		_label(line, "●  " + Career.GRADES[i], 22, TINTS[i]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(line, "até " + Career.lap(times[i]), 22, INK if won < 0 or i <= won else DIM)
	_gap(side, 4)
	var record := HBoxContainer.new()
	side.add_child(record)
	_label(record, "Seu melhor tempo", 20).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(record, "ainda não feita" if best <= 0.0 else "%s  ·  %s" % [Career.lap(best), Career.GRADES[won] if won >= 0 else "sem medalha"],
		20, DIM if best <= 0.0 else (TINTS[won] if won >= 0 else INK))
	_button(side, "Começar a prova", chosen.emit.bind(_kind, VehicleTraining.Mode.TRIAL, 0), true)
	_button(side, "Treino livre", chosen.emit.bind(_kind, VehicleTraining.Mode.FREE, 0))
	_gap(side, 0, true)
	_label(side, "CONTROLES", 18, AMBER)
	var keys := GridContainer.new()
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 26)
	keys.add_theme_constant_override("v_separation", 4)
	side.add_child(keys)
	var text: String = [MissionList.IN_TANK, MissionList.IN_CHOPPER, MissionList.IN_JET][_kind]
	for part: String in Settings.hint(text.replace("\n", "      ")).split("      ", false):
		var words := part.strip_edges().split("  ", false, 1)
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 10)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		keys.add_child(cell)
		_label(cell, words[0], 16, INK).custom_minimum_size.x = 92
		_label(cell, words[1].strip_edges(), 16, DIM)
