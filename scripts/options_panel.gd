class_name OptionsPanel
extends BasePanels
## Menu de opções. Fica à direita, para as mudanças de vídeo aparecerem no jogo parado ao lado.

const PAGES := ["Controles", "Teclas", "Vídeo", "Som"]
const WIDE := 820.0

## Ação e posição que esperam uma tecla; vazio quando nada está sendo trocado.
var _waiting := []
## Ação -> botões das teclas dela.
var _slots := {}
var _note: Label
var _about: Label
var _full: CheckButton
var _voice: AudioStreamPlayer


func _ready() -> void:
	Settings.video_changed.connect(_show_fullscreen)


static func options(page := 0) -> OptionsPanel:
	var p := OptionsPanel.new()
	p._voice = AudioStreamPlayer.new()
	p._voice.bus = Settings.SPEECH
	p._fill(page)
	return p


func _fill(page: int) -> void:
	_waiting = []
	_slots.clear()
	_voice.stop()
	if _voice.get_parent():
		remove_child(_voice)
	_clear(self)
	_side_panel(WIDE)
	add_child(_voice)
	_column.add_theme_constant_override("separation", 14)
	_label(_column, "OPÇÕES", 34, AMBER)
	_choices(_column, PAGES, page, func(i: int) -> void: _fill.call_deferred(i), 20)
	_gap(_column, 4)
	match page:
		0:
			_fill_controls()
		1:
			_fill_keys()
		2:
			_fill_video()
		3:
			_fill_sound()
	_gap(_column, 0, page != 1)
	_close_button(_column)


func _fill_controls() -> void:
	_slider("Sensibilidade do mouse", Game.sensitivity, 0.2, 3.0, 0.1, func(v: float) -> String: return "%.1f" % v,
		func(v: float) -> void:
			Game.sensitivity = v
			Game.save_config())
	_check("Legendas das falas", Game.captions, Game.set_captions)


# --- Teclas ------------------------------------------------------------------

func _fill_keys() -> void:
	_note = _label(_column, "", 17, DIM, true)
	_note.custom_minimum_size.y = 48
	_tell()
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	scroll.add_child(list)
	var group := ""
	for action: String in Settings.ACTIONS:
		var info: Dictionary = Settings.ACTIONS[action]
		if info.group != group:
			group = info.group
			_label(list, group, 16, AMBER)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		list.add_child(row)
		var title := _label(row, info.title, 18)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var buttons: Array[Button] = []
		for slot in Settings.SLOTS:
			var b := _button(row, "", _wait_key.bind(action, slot))
			b.custom_minimum_size = Vector2(142, 36)
			b.add_theme_font_size_override("font_size", 17)
			buttons.append(b)
		# Espaço para a barra de rolagem não encostar nos botões.
		var margin := Control.new()
		margin.custom_minimum_size.x = 8
		row.add_child(margin)
		_slots[action] = buttons
	_show_keys()
	_button(_column, "Restaurar as teclas padrão", func() -> void:
		Settings.reset_keys()
		_show_keys()
		_tell("Teclas padrão restauradas."))


func _tell(text := "Clique em um espaço e aperte a tecla ou o botão do mouse. Esc, F3 e F11 são fixas.", color := DIM) -> void:
	_note.text = text
	_note.add_theme_color_override("font_color", color)


func _show_keys() -> void:
	for action: String in _slots:
		for slot in Settings.SLOTS:
			var b: Button = _slots[action][slot]
			b.text = "..." if _waiting == [action, slot] else Settings.name_of(Settings.keys[action][slot])
			# Uma ação sem nenhuma tecla não pode passar despercebida.
			b.add_theme_color_override("font_color", BAD if not Settings.is_bound(action) else INK)


func _wait_key(action: String, slot: int) -> void:
	_waiting = [action, slot]
	_show_keys()
	_tell("%s: aperte a nova tecla. Esc cancela, e Delete deixa o espaço vazio." % Settings.ACTIONS[action].title, AMBER)


func _input(event: InputEvent) -> void:
	if _waiting.is_empty() or not (event is InputEventKey or event is InputEventMouseButton):
		return
	# Nada do que se aperta durante a troca pode chegar aos botões ou fechar a tela.
	get_viewport().set_input_as_handled()
	var code := Settings.code_of(event)
	if code == Settings.NONE:
		return
	var action: String = _waiting[0]
	var slot: int = _waiting[1]
	if code != KEY_ESCAPE and code in Settings.RESERVED:
		_tell("%s é fixa. Aperte outra tecla, ou Esc para cancelar." % Settings.name_of(code), BAD)
		return
	_waiting = []
	if code == KEY_ESCAPE:
		_tell()
	else:
		var losers := Settings.set_key(action, slot, Settings.NONE if code == KEY_DELETE else code)
		if not Settings.is_bound(action):
			_tell("%s ficou sem tecla." % Settings.ACTIONS[action].title, BAD)
		elif losers:
			_tell("%s saiu de: %s." % [Settings.name_of(code), ", ".join(losers)], AMBER)
		else:
			_tell()
	_show_keys()


# --- Vídeo e som -------------------------------------------------------------

func _fill_video() -> void:
	_label(_column, "Qualidade gráfica", 19)
	_choices(_column, Settings.QUALITY.map(func(q: Dictionary) -> String: return q.title), Settings.quality, func(i: int) -> void:
		Settings.set_quality(i)
		_about.text = Settings.QUALITY[i].about, 18)
	_about = _label(_column, Settings.QUALITY[Settings.quality].about, 16, DIM, true)
	_slider("Resolução do cenário", Settings.render_scale * 100.0, Settings.SCALE_MIN * 100.0, 100.0, 5.0, _percent,
		func(v: float) -> void: Settings.set_render_scale(v / 100.0))
	_label(_column, "Diminua para ganhar desempenho. Os textos e a mira continuam nítidos.", 16, DIM, true)
	_slider("Campo de visão", Settings.fov, Settings.FOV_MIN, Settings.FOV_MAX, 1.0,
		func(v: float) -> String: return "%d°" % v, Settings.set_fov)
	_gap(_column, 4)
	_full = _check("Tela cheia (F11)", Settings.fullscreen, Settings.set_fullscreen)
	_check("Sincronizar com o monitor (V-Sync)", Settings.vsync, Settings.set_vsync)
	var fps := _check("Mostrar FPS (F3)", Game.show_fps, Game.set_show_fps)
	# A tecla F3 também funciona com o menu aberto.
	Game.show_fps_changed.connect(fps.set_pressed_no_signal)


## F11 também funciona com o menu aberto.
func _show_fullscreen() -> void:
	if is_instance_valid(_full):
		_full.set_pressed_no_signal(Settings.fullscreen)


func _fill_sound() -> void:
	# Ao soltar o controle, uma amostra mostra o volume novo.
	_volume("Volume geral", &"Master", func() -> void: Sfx.play("shot", -6.0, 0.0))
	_volume("Efeitos", Settings.EFFECTS, func() -> void: Sfx.play("shot", -6.0, 0.0))
	_volume("Falas", Settings.SPEECH, func() -> void:
		_voice.stream = load("res://audio/radio/follow_1.ogg")
		_voice.play())


func _volume(title: String, bus: StringName, sample: Callable) -> void:
	var s := _slider(title, Settings.volumes[bus] * 100.0, 0.0, 100.0, 5.0, _percent,
		func(v: float) -> void: Settings.set_volume(bus, v / 100.0))
	s.drag_ended.connect(func(changed: bool) -> void:
		if changed:
			sample.call())


# --- Peças -------------------------------------------------------------------

func _percent(v: float) -> String:
	return "%d%%" % roundi(v)


func _slider(title: String, value: float, low: float, high: float, step: float, show: Callable, action: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_column.add_child(row)
	_label(row, title, 19).custom_minimum_size.x = 240
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = value
	s.custom_minimum_size.y = 36
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(s)
	var number := _label(row, show.call(value), 19, AMBER)
	number.custom_minimum_size.x = 64
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float) -> void:
		number.text = show.call(v)
		action.call(v))
	return s


func _check(title: String, on: bool, action: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.text = title
	b.add_theme_font_size_override("font_size", 19)
	b.button_pressed = on
	b.toggled.connect(action)
	_column.add_child(b)
	return b
