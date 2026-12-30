extends Control
## Voo da Ilha do Farol. A cena e os sons ficam na missão para pausar
## com ela e desaparecer juntos, inclusive se o jogador sair pela pausa.

signal done

const CALL := 1.6
const CABIN := 3.8
const RESPONSE := 6.3
const FADE := 8.1
const END := 10.7
const RADIO := "res://audio/radio/zm_radio.ogg"
const COUGH := "res://audio/radio/zm_tosse.ogg"
const GREEN := QuarantineWorld.GREEN
## A ordem de ocupação pela direita é 0, 2, 1. O jogador fica no lugar livre.
const EYE := Airframe.SEATS[3] + Vector3.UP * 0.8

var elapsed := 0.0
var patient := ""
var _player: Player
var _craft: Airframe
var _rotor: AudioStreamPlayer3D
var _origin: Vector3
var _subject: SoldierBody
var _camera := Camera3D.new()
var _audio := AudioStreamPlayer.new()
var _cabin := false
var _beacon := Node3D.new()
var _keys: String
var _door_hint: String


func begin(player: Player, craft: Airframe, rotor: AudioStreamPlayer3D, sample: MeshInstance3D, sick: String, exposed: bool) -> void:
	process_priority = -1
	_player = player
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_keys = Settings.hint("{camera+}  Câmera       {jump+}  Pular cena")
	_door_hint = Settings.hint("{fire}  Atirar da porta       ")
	_craft = craft
	_rotor = rotor
	_origin = craft.position
	patient = sick
	if not sick.is_empty():
		_subject = craft.passengers[0]
		_subject.rotation.y -= 0.4
	elif exposed:
		patient = "Você"
	craft.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	craft.add_child(_camera)
	_camera.make_current()
	_audio.bus = Settings.EFFECTS
	add_child(_audio)
	_craft.add_child(_beacon)
	_beacon.position = Vector3(0, 3.65, 6.9)
	World.Night.beacon(_beacon, Vector3.ZERO, QuarantineWorld.RED)
	World.Night.light(_beacon, Vector3.UP * 0.15, QuarantineWorld.RED, 2.8, 1.8)
	_secure_sample(sample)
	_fly()


func _secure_sample(sample: MeshInstance3D) -> void:
	# O frasco é o mesmo que saiu do laboratório, preso entre os bancos.
	sample.reparent(_craft, false)
	sample.position = Vector3(0, 1.28, 0.2)
	sample.material_override = Kit.mat(Color("279667"), 1.2)
	sample.show()
	Kit.box(_craft, Vector3(0.61, 0.12, 0.61), Vector3(0, 0.93, 0.2), QuarantineWorld.INK)
	for x in [-0.21, 0.21]:
		for z in [-0.21, 0.21]:
			Kit.cylinder(_craft, 0.025, 0.025, 0.64, Vector3(x, 1.27, 0.2 + z), World.METAL)
	Kit.cylinder(_craft, 0.29, 0.29, 0.08, Vector3(0, 1.61, 0.2), QuarantineWorld.INK)
	World.Night.light(_craft, sample.position, GREEN, 1.65, 0.35)
	World.Night.light(_craft, Vector3(1.9, 2.25, 0.35), Color("c4ddff"), 4.2, 1.55)
	World.Night.light(_craft, Vector3(0, 2.2, -1.25), Color("ff784b"), 3.0, 1.4)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("jump"):
		_finish()
	elif event.is_action_pressed("camera"):
		if _player.at_door():
			_resume_scene()
		else:
			_cabin = not _cabin
	else:
		return
	get_viewport().set_input_as_handled()


func _resume_scene() -> void:
	_player.door_view(false)
	_camera.make_current()


func _finish() -> void:
	set_process(false)
	set_process_input(false)
	_resume_scene()
	_audio.stop()
	_rotor.stop()
	elapsed = END
	queue_redraw()
	done.emit()


func _process(delta: float) -> void:
	var previous := elapsed
	elapsed += delta
	if elapsed >= END:
		_finish()
		return
	if elapsed >= FADE:
		if _player.at_door():
			_resume_scene()
	elif _player.door_requested() and not _player.at_door():
		_player.door_view(true)
	if previous < CALL and elapsed >= CALL:
		_play(load(RADIO), -2)
	if previous < CABIN and elapsed >= CABIN:
		_cabin = true
	if previous < RESPONSE and elapsed >= RESPONSE:
		if patient.is_empty():
			_play(Sfx.stream("click"), -7)
		else:
			_play(load(COUGH), -3)
	_fly()
	queue_redraw()


func _play(clip: AudioStream, db: float) -> void:
	_audio.stream = clip
	_audio.volume_db = db
	_audio.play()


func _fly() -> void:
	var lift := smoothstep(0, 5.8, elapsed)
	_craft.position = _origin + Vector3(0, 35 * lift, -1.4 * elapsed * elapsed)
	_craft.rotation.x = -0.1 * lift
	_beacon.visible = fmod(elapsed, 1.2) < 0.16
	_craft.wash(0)
	# A câmera na porta fica vários metros mais perto do rotor.
	_rotor.volume_db = -6 - 9 * smoothstep(0.5, CALL, elapsed) - 48 * smoothstep(FADE, FADE + 0.5, elapsed)
	if _cabin:
		_rotor.volume_db -= 9
	var cough := _passengers()
	_frame_shot(lift, cough)


func _passengers() -> float:
	# Os dois impulsos acompanham a tosse gravada, em 0,22 e 0,95 s.
	var cough := 0.0
	if not patient.is_empty():
		for beat in [0.22, 0.95]:
			var t: float = elapsed - RESPONSE - beat
			cough += smoothstep(-0.06, 0.09, t) * (1.0 - smoothstep(0.1, 0.48, t))
	for index: int in _craft.passengers:
		var body := _craft.passengers[index]
		body.torso.rotation.x = 0.025 * sin(elapsed * 2.3 + index)
		if body == _subject:
			body.torso.rotation.x -= 0.38 * cough + 0.12 * smoothstep(RESPONSE, FADE, elapsed)
			body.arms.rotation.x = -0.6 + 0.24 * cough
		elif not patient.is_empty():
			var turn := smoothstep(RESPONSE + 0.4, RESPONSE + 1.1, elapsed)
			body.torso.rotation.y = (-0.85 if index == 0 else 0.85) * turn
	return cough


func _frame_shot(lift: float, cough: float) -> void:
	var eye: Vector3
	var focus: Vector3
	if not _cabin:
		eye = Vector3(9, 4.2 + 2 * lift, -6.5).rotated(Vector3.UP, minf(elapsed, CABIN) * 0.075)
		focus = Vector3(0, 1.3, 0.5)
		_camera.fov = 45
	elif _subject:
		eye = Vector3(2.95 - 0.5 * smoothstep(CABIN, FADE, elapsed), 1.85, 0.35)
		focus = Vector3(0.64, 1.48, -0.43)
		_camera.fov = 42
	else:
		eye = EYE - Vector3.UP * 0.09 * cough
		focus = Vector3(0.27, 1.31 - 0.2 * cough, 0.36)
		_camera.fov = 57
	_camera.transform = Transform3D(Basis.looking_at(focus - eye), eye)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, 64), Color.BLACK)
	draw_rect(Rect2(0, h - 104, w, 104), Color.BLACK)
	draw_string(font, Vector2(44, 40), "ILHA DO FAROL    /    AMOSTRA A BORDO", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GREEN)
	var controls := _keys if _player.at_door() or elapsed >= FADE else _door_hint + _keys
	draw_string(font, Vector2(0, 40), controls, HORIZONTAL_ALIGNMENT_RIGHT, w - 166, 17, Hud.INK)
	var sender := ""
	var line := ""
	if elapsed >= CALL and elapsed < RESPONSE - 0.3:
		sender = "CENTRAL    /    RÁDIO"
		line = "Equipe de resgate, confirmem se todos os passageiros estão livres de infecção."
	elif elapsed >= RESPONSE:
		if patient.is_empty():
			sender = "RESGATE    /    RÁDIO"
			line = "Sem sintomas a bordo. Amostra isolada."
		elif Game.captions and elapsed >= RESPONSE + 0.22:
			sender = patient.to_upper()
			line = "[Tosse]"
	draw_string(font, Vector2(0, h - 67), sender, HORIZONTAL_ALIGNMENT_CENTER, w, 18, Hud.ACCENT)
	draw_string(font, Vector2(0, h - 29), line, HORIZONTAL_ALIGNMENT_CENTER, w, 26, Hud.INK)
	var shade := smoothstep(FADE, FADE + 0.45, elapsed)
	draw_rect(Rect2(Vector2.ZERO, size), Color(Color.BLACK, shade))
	var title := smoothstep(FADE + 0.6, FADE + 1, elapsed) * (1 - smoothstep(END - 0.4, END, elapsed))
	draw_string(font, Vector2(0, h * 0.5 + 14), "Continua…", HORIZONTAL_ALIGNMENT_CENTER, w, 46, Color(Hud.INK, title))
