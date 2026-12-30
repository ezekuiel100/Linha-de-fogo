extends Node
## Autoload: efeitos sonoros sintetizados ao abrir o jogo.
## Para trocar por gravações, basta colocar outro AudioStream em `_sounds`.

const RATE := 22050
const FLYBY_PEAK := 0.022
const ROOM_BUS := &"Interior"
const LOCAL_FX := ["shot", "shot_heavy", "shot_long", "shot_silenced", "pistol_silenced", "machine_gun",
	"rocket", "reload", "reload_heavy", "pump", "bolt", "shell", "swap", "click", "throw", "step", "impact"]

## Teclas que andam entre os botões dos menus.
const UI_MOVES := [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]

## Último som de menu tocado, para os testes.
var last_ui := ""
var _ui_time := -1000
var _wind_player := AudioStreamPlayer.new()
var _sounds: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 7
	# Os automáticos alternam amostras. A variação de tom na reprodução é menor que
	# a diferença entre o estampido do fuzil e o golpe grave da metralhadora.
	_sounds["shot"] = _burst(0.46, 98, 0.81, 0.88, 0.061)
	_sounds["machine_gun"] = _burst(0.36, 73, 0.56, 0.91, 0.048)
	_sounds["enemy_shot"] = _burst(0.5, 112, 0.43, 0.68, 0.074)
	_sounds["pistol"] = _gunshot(0.28, 152, 0.76, 0.61, 0.046)
	_sounds["pistol_silenced"] = _gunshot(0.18, 183, 0.16, 0.42, 0.039)
	_sounds["shot_silenced"] = _gunshot(0.24, 125, 0.2, 0.49, 0.054)
	_sounds["shot_heavy"] = _gunshot(0.74, 62, 0.45, 0.98)
	_sounds["shot_long"] = _gunshot(1.18, 82, 0.98, 0.98)
	_sounds["sniper_shot"] = _gunshot(1.1, 66, 0.74, 0.84)
	_sounds["flyby"] = _flyby()
	_sounds["pulse"] = _pulse()
	_sounds["step"] = _noise_hit(0.11, 38.0, 0.16, 0.35)
	_sounds["impact"] = _noise_hit(0.12, 45.0, 0.5, 0.5)
	_sounds["body"] = _noise_hit(0.16, 30.0, 0.12, 0.8)
	_sounds["hurt"] = _noise_hit(0.25, 16.0, 0.08, 0.9)
	_sounds["click"] = _clicks([0.0], 0.08)
	_sounds["reload"] = _clicks([0.15, 0.95, 1.05, 1.65, 1.75], 2.0)
	_sounds["hit"] = _tone([1500.0], 0.05, 0.35)
	_sounds["kill"] = _tone([900.0, 1350.0], 0.07, 0.35)
	_sounds["win"] = _tone([392.0, 523.0, 659.0, 784.0], 0.2, 0.3)
	_sounds["lose"] = _tone([330.0, 262.0, 196.0], 0.32, 0.3)
	_sounds["wind"] = _wind(5.0)
	_sounds["explosion"] = _explosion(2.2)
	_sounds["rotor"] = _rotor(1.0, 11)
	_sounds["cannon"] = _gunshot(1.48, 46, 0.56, 0.95)
	_sounds["engine"] = _engine(1.0)
	_sounds["jet"] = _jet(1.6)
	_sounds["rocket"] = _whoosh(0.9, true)
	_sounds["whoosh"] = _whoosh(0.9)
	_sounds["ping"] = _tone([2300.0], 0.09, 0.3)
	_sounds["crack"] = _clicks([0.0, 0.04, 0.1, 0.16, 0.3], 0.5)
	_sounds["swap"] = _clicks([0.03, 0.19], 0.3)
	_sounds["throw"] = _noise_hit(0.22, 14.0, 0.25, 0.3)
	_sounds["bounce"] = _tone([620.0], 0.06, 0.25)
	_sounds["beep"] = _tone([1250.0], 0.07, 0.3)
	_sounds["done"] = _tone([660.0, 990.0], 0.11, 0.3)
	_sounds["pump"] = _action([0.0, 0.15], 510, 0.3)
	_sounds["bolt"] = _action([0.0, 0.09, 0.32, 0.395], 860, 0.49)
	_sounds["shell"] = _clicks([0.2, 0.26], 0.4)
	_sounds["reload_heavy"] = _clicks([0.2, 0.9, 1.0, 1.9, 2.6, 2.7, 3.5, 3.6], 4.2)
	_sounds["ui_hover"] = _latch([0.0], 2100.0, 0.03, 0.2)
	_sounds["ui_press"] = _latch([0.0, 0.045], 520.0, 0.16, 0.6)
	# Vale para qualquer botão, de qualquer menu.
	get_tree().node_added.connect(_watch_button)

	# Reflexões curtas das paredes, com a cauda abafada pelas superfícies.
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, ROOM_BUS)
	AudioServer.set_bus_send(index, Settings.EFFECTS)
	var reverb := AudioEffectReverb.new()
	reverb.predelay_msec = 19.0
	reverb.room_size = 0.58
	reverb.damping = 0.54
	reverb.wet = 0.46
	reverb.dry = 0.88
	AudioServer.add_bus_effect(index, reverb)
	# Mantém a soma de rajadas, impactos e vozes abaixo da saturação.
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.2
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Master"), limiter)
	_wind_player.stream = _sounds["wind"]
	_wind_player.bus = Settings.EFFECTS
	_wind_player.volume_db = -22.0
	add_child(_wind_player)
	_wind_player.play()


func _watch_button(node: Node) -> void:
	if node is BaseButton and not node.has_meta("ui_sound"):
		node.set_meta("ui_sound", true)
		node.mouse_entered.connect(_ui_hover.bind(node))
		node.focus_entered.connect(func() -> void:
			# O foco também muda com o clique e ao abrir o menu, que não pedem este som.
			if UI_MOVES.any(func(move: StringName) -> bool: return Input.is_action_pressed(move)):
				_ui_hover(node))
		node.pressed.connect(func() -> void: _ui("ui_press", -8.0))


func _ui_hover(button: BaseButton) -> void:
	# Um clique que refaz a tela põe outro botão sob o mouse, e uma passada rápida cruza vários.
	if not button.disabled and Time.get_ticks_msec() - _ui_time > (150 if last_ui == "ui_press" else 40):
		_ui("ui_hover", -14.0)


func _ui(sound: String, volume_db: float) -> void:
	last_ui = sound
	_ui_time = Time.get_ticks_msec()
	play(sound, volume_db, 0.03)


## Volumes locais acompanham a rotação da casa e saem junto com o mapa.
func room(node: Node3D, bounds: AABB) -> void:
	node.set_meta("room_bounds", bounds)
	node.add_to_group("rooms")


func indoors(pos: Vector3) -> bool:
	for node: Node3D in get_tree().get_nodes_in_group("rooms"):
		var bounds: AABB = node.get_meta("room_bounds")
		if bounds.has_point(node.to_local(pos)):
			return true
	return false


func _listener_inside() -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and indoors(camera.global_position)


func _process(delta: float) -> void:
	var target := -37.0 if _listener_inside() else -22.0
	_wind_player.volume_db = move_toward(_wind_player.volume_db, target, delta * 32.0)


## Gerados só na primeira visita à ilha, no mesmo barramento dos demais efeitos.
func prepare_quarantine() -> void:
	if _sounds.has("zm_stomp"):
		return
	_sounds["zm_stomp"] = _noise_hit(0.53, 9.0, 0.035, 1.0)
	_sounds["zm_turn"] = _noise_hit(1.1, 2.6, 0.13, 0.74)
	_sounds["zm_bell"] = _bell()
	for alarm: bool in [false, true]:
		var samples := PackedFloat32Array()
		samples.resize(int(RATE * (3.6 if alarm else 1.4)))
		var phase := 0.0
		for i in samples.size():
			var t := float(i) / RATE
			var f := 405 + 136 * sin(4.8 * t) if alarm else 165 + 90 * sin(2.9 * t) + 13 * sin(72 * t)
			phase += TAU * f / RATE
			var amp := minf(1.0, t * 10) * minf(1.0, (samples.size() - i) * 4.0 / RATE)
			var rasp := 0.0 if alarm else _rng.randf_range(-0.18, 0.18)
			samples[i] = amp * (0.4 * sin(phase) + 0.21 * sin(phase * 2.01) + 0.14 * sin(phase * 3.04) + rasp)
		_sounds["zm_siren" if alarm else "zm_scream"] = _wav(samples)


## Impacto de metal e ressonâncias do bronze. Os agudos se apagam primeiro.
func _bell() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(5.0 * RATE))
	for i in out.size():
		var t := float(i) / RATE
		var strike := _rng.randf_range(-0.38, 0.38) * exp(-t * 82)
		var hum := 0.34 * sin(TAU * 147 * t) * exp(-t * 0.86)
		hum += (0.22 * sin(TAU * 301 * t) + 0.14 * sin(TAU * 303 * t)) * exp(-t * 1.15)
		hum += 0.17 * sin(TAU * 723 * t) * exp(-t * 2.4) + 0.13 * sin(TAU * 1112 * t) * exp(-t * 4.7)
		out[i] = (strike + hum) * minf(1, t * 400) * minf(1, (5.0 - t) * 4)
	return _wav(out)


func stream(sound: String) -> AudioStream:
	return _sounds[sound]


func play(sound: String, volume_db := 0.0, pitch_var := 0.05, pitch := 1.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = ROOM_BUS if sound in LOCAL_FX and _listener_inside() else Settings.EFFECTS
	p.stream = _sounds[sound]
	p.volume_db = volume_db
	p.pitch_scale = pitch * randf_range(1.0 - pitch_var, 1.0 + pitch_var)
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()
	return p


func play_at(sound: String, pos: Vector3, volume_db := 0.0, max_dist := 120.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.bus = ROOM_BUS if indoors(pos) else Settings.EFFECTS
	p.stream = _sounds[sound]
	p.volume_db = volume_db
	p.unit_size = 12.0
	p.max_distance = max_dist
	if sound in ["enemy_shot", "machine_gun", "sniper_shot", "pistol"]:
		p.max_db = -2.0
	p.pitch_scale = randf_range(0.93, 1.07)
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = pos
	p.play()


func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = samples.size()
	return s


func _burst(dur: float, hz: float, bright: float, gain: float, cycle: float) -> AudioStreamRandomizer:
	var shots := AudioStreamRandomizer.new()
	shots.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	for i in 3:
		shots.add_stream(i, _gunshot(dur, hz, bright, gain, cycle))
	return shots


## Frente de pressão curta, gases, golpe grave e reflexos progressivamente mais abafados.
## O mecanismo volta a fechar em `cycle`. As armas manuais fazem isso em outra ação.
func _gunshot(dur: float, hz: float, bright: float, gain: float, cycle := 0.0) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	var muffled := bright < 0.3
	var width := clampf(95.0 / hz, 0.52, 2.2)
	var low := 0.0
	var mid := 0.0
	var phase := 0.0
	var echo := 0.0
	var early := int(RATE * _rng.randf_range(0.029, 0.042) * width)
	var late := int(RATE * dur * _rng.randf_range(0.2, 0.25))
	for i in out.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		low += (n - low) * 0.05
		mid += (n - mid) * bright
		var crack := (n - low) * bright * 2.4 * exp(-t * 145)
		var blast := mid * 1.85 * exp(-t * 38 / width)
		phase += TAU * hz * (0.78 + 1.65 * exp(-t * 95)) / RATE
		var thump := (sin(phase) + low * 2.8) * exp(-t * 32 / width)
		var tail := (low * 1.42 + mid * 0.18) * exp(-t * 5.0 / dur)
		if not muffled and i >= early:
			var bounce := out[i - early] * 0.28
			if i >= late:
				bounce += out[i - late] * 0.15
			echo += (bounce - echo) * 0.26
		var shot := crack + blast + thump + (tail + echo) * (0.18 if muffled else 1.0)
		out[i] = tanh(shot) * gain * minf(t * 6400, 1) * minf((dur - t) * 35, 1)
	if cycle > 0:
		_metal(out, cycle, 920.0 / width, 0.29)
	return _wav(out)


func _metal(out: PackedFloat32Array, start: float, hz: float, gain: float) -> void:
	var first := int(start * RATE)
	for i in mini(int(RATE * 0.07), out.size() - first):
		var t := float(i) / RATE
		var click := _rng.randf_range(-1.0, 1.0) * exp(-t * 280)
		var ring := sin(TAU * hz * t) * 0.55 + sin(TAU * hz * 2.63 * t) * 0.28
		out[first + i] += (click + ring * exp(-t * 96)) * gain


## Atrito do trilho seguido da batida da trava em cada movimento da mão.
func _action(times: Array, hz: float, dur: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	for start: float in times:
		var low := 0.0
		for i in int(0.062 * RATE):
			var f := i / (0.062 * RATE)
			low += (_rng.randf_range(-1, 1) - low) * (0.12 + 0.36 * f)
			out[int(start * RATE) + i] = low * sin(PI * f) * 0.54
		_metal(out, start + 0.052, hz, 0.53)
		_metal(out, start + 0.064, hz * 1.6, 0.26)
	return _wav(out)


## O estalo corta o ar no ponto mais próximo e o assobio perde altura na saída.
func _flyby() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(0.19 * RATE))
	var phase := 0.0
	var air := 0.0
	var flutter := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		air += (n - air) * 0.37
		flutter += (n - flutter) * 0.022
		var hz := 2250.0 - 1180.0 * smoothstep(0.0, 0.058, t) - 480.0 * t / 0.19
		phase += TAU * (hz + 480.0 * flutter) / RATE
		var whistle := sin(phase) * (0.18 + 0.72 * flutter)
		var snap := (n - air) * exp(-absf(t - FLYBY_PEAK) * 490)
		var env := smoothstep(0.0, FLYBY_PEAK, t) * exp(-maxf(0, t - FLYBY_PEAK) * 23)
		out[i] = tanh((air * 0.93 + whistle) * env + snap) * minf(1, (0.19 - t) * 50)
	return _wav(out)


## Batida dupla ouvida em meio a uma rajada próxima.
func _pulse() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(0.56 * RATE))
	for start: float in [0.0, 0.175]:
		var first := int(start * RATE)
		for i in int(0.32 * RATE):
			var t := float(i) / RATE
			var beat := sin(TAU * (78.0 - 74.0 * t) * t) + 0.28 * sin(TAU * 117 * t)
			out[first + i] += beat * minf(1, t * 170) * exp(-t * 23) * (0.76 if first == 0 else 0.48)
	return _wav(out)


func _noise_hit(dur: float, decay: float, brightness: float, gain: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	var low := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (_rng.randf_range(-1.0, 1.0) - low) * brightness
		out[i] = low * exp(-t * decay) * gain * 1.8
	return _wav(out)


func _clicks(times: Array, dur: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	for start: float in times:
		var first := int(start * RATE)
		for k in int(0.05 * RATE):
			if first + k >= out.size():
				break
			var t := float(k) / RATE
			out[first + k] += (_rng.randf_range(-0.4, 0.4) + sin(TAU * 1900.0 * t) * 0.3) * exp(-t * 110.0)
	return _wav(out)


## Trava de metal: um estalo curto de ruído com um corpo grave ou agudo, uma vez em cada tempo.
func _latch(times: Array, hz: float, dur: float, gain: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	for n in times.size():
		var first := int(times[n] * RATE)
		for i in range(first, out.size()):
			var t := float(i - first) / RATE
			var body := sin(TAU * hz * t) * exp(-t * 60.0) + sin(TAU * hz * 2.76 * t) * exp(-t * 95.0) * 0.5
			var snap := _rng.randf_range(-1.0, 1.0) * exp(-t * 420.0)
			out[i] += (body * 0.7 + snap * 0.6) * gain * (1.0 if n == 0 else 0.65) * clampf((dur - i / float(RATE)) * 200.0, 0.0, 1.0)
	return _wav(out)


func _tone(notes: Array, note_dur: float, gain: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	var per := int(note_dur * RATE)
	out.resize(per * notes.size())
	for n in notes.size():
		for k in per:
			var t := float(k) / RATE
			var env := minf(t * 200.0, 1.0) * (1.0 - float(k) / per)
			out[n * per + k] = sin(TAU * float(notes[n]) * t) * env * gain
	return _wav(out)


func _explosion(dur: float, punch := 1.0) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	var low := 0.0
	var rumble := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		low += (n - low) * 0.3
		rumble += (n - rumble) * 0.035
		var boom := sin(TAU * 48.0 * punch * t * (1.0 - t * 0.25)) * exp(-t * 5.0 * punch) * punch
		out[i] = (low * exp(-t * 11.0) * 1.3 + rumble * exp(-t * 2.2) * 4.5 + boom) * 0.8 * clampf((dur - t) * 4.0, 0.0, 1.0)
	return _wav(out)


## Motor a diesel: harmônicos graves de ciclo inteiro, para o laço fechar sem estalo.
func _engine(dur: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	var low := 0.0
	for i in out.size():
		var t := float(i) / out.size()
		low += (_rng.randf_range(-1.0, 1.0) - low) * 0.08
		var fire := 0.6 + 0.4 * sin(TAU * t * 22.0)
		var tone := sin(TAU * t * 44.0) * 0.5 + sin(TAU * t * 88.0) * 0.28 + sin(TAU * t * 131.0) * 0.14
		out[i] = (tone * fire + low * 1.1 * fire) * 0.55
	return _wav(out, true)


## Turbina: chiado grave com um apito fino. O fim se mistura ao começo, para o laço não estalar.
func _jet(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var fade := int(0.25 * RATE)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var low := 0.0
	var mid := 0.0
	for i in raw.size():
		var white := _rng.randf_range(-1.0, 1.0)
		low += (white - low) * 0.05
		mid += (white - mid) * 0.35
		var t := float(i) / n
		raw[i] = low * 2.0 + mid * 0.28 + sin(TAU * t * dur * 1240.0) * 0.035 + sin(TAU * t * dur * 1865.0) * 0.02
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var k := clampf(float(i) / fade, 0.0, 1.0)
		out[i] = (raw[i] * sqrt(k) + (raw[n + i] * sqrt(1.0 - k) if i < fade else 0.0)) * 0.6
	return _wav(out, true)


func _whoosh(dur: float, launch := false) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	var low := 0.0
	for i in out.size():
		var t := float(i) / out.size()
		low += (_rng.randf_range(-1.0, 1.0) - low) * lerpf(0.6, 0.12, t)
		out[i] = low * minf(t * 25.0, 1.0) * pow(1.0 - t, 1.5) * 1.2
		if launch:
			var blast := sin(TAU * 68 * t) + low * 2.4
			out[i] = tanh(out[i] + blast * exp(-t * 18) * minf(1, t * 1600))
	return _wav(out)


## Batida das pás: pulsos graves que terminam em silêncio, para o laço não estalar.
func _rotor(dur: float, pulses: int) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	var low := 0.0
	for i in out.size():
		low += (_rng.randf_range(-1.0, 1.0) - low) * 0.12
		var phase := fposmod(float(i) / out.size() * pulses, 1.0)
		var env := minf(phase * 12.0, 1.0) * exp(-phase * 5.0) * minf((1.0 - phase) * 8.0, 1.0)
		out[i] = (low * 2.4 + sin(TAU * phase * 3.0) * 0.5) * env
	return _wav(out, true)


func _wind(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / n
		low += (_rng.randf_range(-1.0, 1.0) - low) * 0.03
		# O volume cai a zero nas pontas para o laço não estalar.
		out[i] = low * 3.0 * (0.6 + 0.4 * sin(TAU * t * 2.0)) * minf(minf(t, 1.0 - t) * 12.0, 1.0)
	return _wav(out, true)
