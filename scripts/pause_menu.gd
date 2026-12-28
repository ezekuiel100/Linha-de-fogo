class_name PauseMenu
extends MenuScreen
## Pausa, na missão ou na base: as ações à esquerda; o andamento e as teclas à direita.

## Texto de cima da coluna, ações como [texto, ação] e o que vai no painel.
var _where: String
var _items: Array
var _facts: Array
var _goals: Array[Dictionary]
var _note: String
var _keys_text: String
var _night: bool
var _squad: bool


## `facts` são pares [nome, valor]; `goals`, os objetivos da missão, como em Hud.set_objectives().
func _init(where: String, items: Array, facts: Array, goals: Array[Dictionary], note: String, keys: String, night := false, squad := false) -> void:
	super()
	_where = where
	_items = items
	_facts = facts
	_goals = goals
	_note = note
	_keys_text = keys
	_night = night
	_squad = squad


func _ready() -> void:
	_backdrop()
	_add_column(560)
	_label(column, "PAUSADO", 64, ACCENT)
	_label(column, _where, 20, INK, true)
	_gap(column, 14)
	_actions(_items)[0].grab_focus(true)
	var lines := _add_side(520)
	if not _goals.is_empty():
		_label(lines, "OBJETIVOS", 16, ACCENT)
		for goal in _goals:
			_label(lines, ("✓  " if goal.done else "•  ") + goal.text, 18, DIM if goal.done else INK, true)
		_gap(lines, 8)
	if not _facts.is_empty():
		_label(lines, "ANDAMENTO", 16, ACCENT)
		for fact: Array in _facts:
			_fact(lines, fact[0], fact[1])
		_gap(lines, 8)
	if _note != "":
		_label(lines, _note, 18, INK, true)
		_gap(lines, 8)
	_controls(lines, _keys_text, _night, _squad)
