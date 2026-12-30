extends Node
## Autoload: teclas, vídeo e som escolhidos no menu de opções.
## Vem antes de Sfx na lista de autoloads, porque cria os canais de som.

signal keys_changed
signal video_changed

const EFFECTS := &"Efeitos"
const SPEECH := &"Falas"

const FOV_DEFAULT := 75.0
const FOV_MIN := 60.0
const FOV_MAX := 90.0
const SCALE_MIN := 0.5

## `shadow` é o tamanho do mapa de sombras, e `reach`, a parte da distância original delas.
const QUALITY: Array[Dictionary] = [
	{"title": "Baixa", "about": "Sombras simples e de perto, sem oclusão de ambiente. Para computadores modestos.",
		"msaa": Viewport.MSAA_DISABLED, "smooth": Viewport.SCREEN_SPACE_AA_FXAA, "ssao": false, "shadow": 2048, "reach": 0.6,
		"splits": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS},
	{"title": "Média", "about": "Sombras completas e contornos um pouco menos suaves, sem oclusão de ambiente.",
		"msaa": Viewport.MSAA_2X, "smooth": Viewport.SCREEN_SPACE_AA_DISABLED, "ssao": false, "shadow": 4096, "reach": 1.0,
		"splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS},
	{"title": "Alta", "about": "Todos os efeitos ligados.",
		"msaa": Viewport.MSAA_4X, "smooth": Viewport.SCREEN_SPACE_AA_DISABLED, "ssao": true, "shadow": 4096, "reach": 1.0,
		"splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS},
]

# Onde cada ação vale. Duas ações só disputam a mesma tecla se valem no mesmo lugar.
const FOOT := 1
const GROUND := 2
const AIR := 4
const ALWAYS := FOOT | GROUND | AIR

## Códigos do mouse, negativos para não se confundirem com as teclas. A roda vale nos dois sentidos.
const LEFT := -MOUSE_BUTTON_LEFT
const RIGHT := -MOUSE_BUTTON_RIGHT
const MIDDLE := -MOUSE_BUTTON_MIDDLE
const WHEEL := -MOUSE_BUTTON_WHEEL_UP
const NONE := 0
## Teclas que cada ação pode ter ao mesmo tempo.
const SLOTS := 3

## Esc, F3 e F11 são fixas e ficam em game.gd.
const RESERVED := [KEY_ESCAPE, KEY_F3, KEY_F11]

const ACTIONS := {
	"move_forward": {"group": "MOVIMENTO", "title": "Para a frente", "where": ALWAYS, "keys": [KEY_W]},
	"move_back": {"group": "MOVIMENTO", "title": "Para trás", "where": ALWAYS, "keys": [KEY_S]},
	"move_left": {"group": "MOVIMENTO", "title": "Para a esquerda", "where": ALWAYS, "keys": [KEY_A]},
	"move_right": {"group": "MOVIMENTO", "title": "Para a direita", "where": ALWAYS, "keys": [KEY_D]},
	"sprint": {"group": "MOVIMENTO", "title": "Correr / impulso voando", "where": FOOT | AIR, "keys": [KEY_SHIFT]},
	"jump": {"group": "MOVIMENTO", "title": "Pular / subir voando", "where": FOOT | AIR, "keys": [KEY_SPACE]},
	"crouch": {"group": "MOVIMENTO", "title": "Agachar / descer / freio de mão", "where": ALWAYS, "keys": [KEY_CTRL, KEY_C]},
	"fire": {"group": "COMBATE", "title": "Atirar", "where": ALWAYS, "keys": [LEFT]},
	"aim": {"group": "COMBATE", "title": "Mirar / foguetes", "where": ALWAYS, "keys": [RIGHT]},
	"reload": {"group": "COMBATE", "title": "Recarregar", "where": FOOT, "keys": [KEY_R]},
	"grenade": {"group": "COMBATE", "title": "Granada / iscas / fumaça", "where": ALWAYS, "keys": [KEY_G]},
	"weapon_1": {"group": "COMBATE", "title": "Arma principal / explosiva", "where": FOOT | GROUND, "keys": [KEY_1]},
	"weapon_2": {"group": "COMBATE", "title": "Pistola / perfurante", "where": FOOT | GROUND, "keys": [KEY_2]},
	"weapon_swap": {"group": "COMBATE", "title": "Alternar arma ou munição", "where": FOOT | GROUND, "keys": [KEY_Q, WHEEL]},
	"interact": {"group": "GERAL", "title": "Usar / entrar e sair", "where": ALWAYS, "keys": [KEY_E]},
	"night_vision": {"group": "GERAL", "title": "Visão noturna", "where": ALWAYS, "keys": [KEY_N]},
	"camera": {"group": "GERAL", "title": "Câmera do veículo", "where": GROUND | AIR, "keys": [KEY_V]},
	"machine_gun": {"group": "GERAL", "title": "Metralhadora do veículo", "where": GROUND, "keys": [KEY_SPACE]},
	"squad_follow": {"group": "ESQUADRÃO", "title": "Sigam-me", "where": ALWAYS, "keys": [KEY_F1]},
	"squad_hold": {"group": "ESQUADRÃO", "title": "Defendam aqui", "where": ALWAYS, "keys": [KEY_F2]},
	"squad_attack": {"group": "ESQUADRÃO", "title": "Ataquem o alvo", "where": ALWAYS, "keys": [KEY_F4, KEY_T, MIDDLE]},
	"squad_quiet": {"group": "ESQUADRÃO", "title": "Silêncio", "where": ALWAYS, "keys": [KEY_F5]},
}

const NAMES := {
	NONE: "—", LEFT: "Mouse esq.", RIGHT: "Mouse dir.", MIDDLE: "Mouse meio", WHEEL: "Roda do mouse",
	-MOUSE_BUTTON_XBUTTON1: "Mouse 4", -MOUSE_BUTTON_XBUTTON2: "Mouse 5",
	KEY_SPACE: "Espaço", KEY_ENTER: "Enter", KEY_UP: "Seta ↑", KEY_DOWN: "Seta ↓", KEY_LEFT: "Seta ←", KEY_RIGHT: "Seta →",
}

## Ação -> lista de SLOTS códigos: tecla física, botão do mouse (negativo) ou NONE.
var keys := {}
var fov := FOV_DEFAULT
var quality := 2
## Parte da resolução da tela em que o cenário 3D é desenhado. A interface não muda.
var render_scale := 1.0
var fullscreen := true
var vsync := true
## Volume de cada canal, de 0 a 1.
var volumes := {&"Master": 1.0, EFFECTS: 1.0, SPEECH: 1.0}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: StringName in [EFFECTS, SPEECH]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_default_keys()
	# Os testes contam com os valores padrão e com a janela que receberam.
	if not Game.testing:
		load_from(Game.CONFIG_PATH)
		_apply_window()
	_apply_keys()
	_apply_volumes()
	_apply_video()


func load_from(path: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	fov = clampf(cfg.get_value("video", "campo_de_visao", FOV_DEFAULT), FOV_MIN, FOV_MAX)
	quality = clampi(cfg.get_value("video", "qualidade", 2), 0, QUALITY.size() - 1)
	render_scale = clampf(cfg.get_value("video", "resolucao_3d", 1.0), SCALE_MIN, 1.0)
	fullscreen = bool(cfg.get_value("video", "tela_cheia", true))
	vsync = bool(cfg.get_value("video", "vsync", true))
	for bus: StringName in volumes:
		volumes[bus] = clampf(cfg.get_value("audio", "volume_" + bus.to_lower(), 1.0), 0.0, 1.0)
	for action: String in ACTIONS:
		var saved: Variant = cfg.get_value("teclas", action, [])
		if saved is Array and saved.size() == SLOTS and saved.all(func(c: Variant) -> bool: return c is int):
			keys[action] = saved


func save_to(path: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("video", "campo_de_visao", fov)
	cfg.set_value("video", "qualidade", quality)
	cfg.set_value("video", "resolucao_3d", render_scale)
	cfg.set_value("video", "tela_cheia", fullscreen)
	cfg.set_value("video", "vsync", vsync)
	for bus: StringName in volumes:
		cfg.set_value("audio", "volume_" + bus.to_lower(), volumes[bus])
	# Só o que foi trocado: assim, um padrão novo chega a quem nunca mexeu na ação.
	for action: String in ACTIONS:
		cfg.set_value("teclas", action, null if keys[action] == _defaults(action) else keys[action])
	cfg.save(path)


func _save() -> void:
	if not Game.testing:
		save_to(Game.CONFIG_PATH)


# --- Teclas ------------------------------------------------------------------

func _defaults(action: String) -> Array:
	var list: Array = ACTIONS[action].keys.duplicate()
	list.resize(SLOTS)
	return list.map(func(code: Variant) -> int: return NONE if code == null else int(code))


func _default_keys() -> void:
	for action: String in ACTIONS:
		keys[action] = _defaults(action)


func reset_keys() -> void:
	_default_keys()
	_apply_keys()
	_save()


## Põe a tecla na ação e a tira de quem a usava no mesmo lugar. Devolve os nomes de quem a perdeu.
func set_key(action: String, slot: int, code: int) -> Array[String]:
	var losers: Array[String] = []
	if code != NONE:
		for other: String in ACTIONS:
			if other != action and not ACTIONS[other].where & ACTIONS[action].where:
				continue
			for i in SLOTS:
				if keys[other][i] == code:
					keys[other][i] = NONE
					if other != action:
						losers.append(ACTIONS[other].title)
	keys[action][slot] = code
	_apply_keys()
	_save()
	return losers


func _apply_keys() -> void:
	for action: String in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for code: int in keys[action]:
			if code > 0:
				var press := InputEventKey.new()
				press.physical_keycode = code as Key
				InputMap.action_add_event(action, press)
			elif code < 0:
				for button: int in ([MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] if code == WHEEL else [-code]):
					var click := InputEventMouseButton.new()
					click.button_index = button as MouseButton
					InputMap.action_add_event(action, click)
	keys_changed.emit()


## Código da tecla ou do botão recém-apertado, ou NONE se o evento for outra coisa.
func code_of(event: InputEvent) -> int:
	if event is InputEventKey and event.pressed and not event.echo:
		return event.physical_keycode if event.physical_keycode else event.keycode
	if event is InputEventMouseButton and event.pressed:
		return WHEEL if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -event.button_index
	return NONE


func is_bound(action: String) -> bool:
	return keys[action].any(func(code: int) -> bool: return code != NONE)


func name_of(code: int) -> String:
	if NAMES.has(code):
		return NAMES[code]
	if code < 0:
		return "Mouse %d" % -code
	# A letra impressa na tecla depende do teclado.
	var label := code as Key
	if DisplayServer.get_name() != "headless":
		label = DisplayServer.keyboard_get_label_from_physical(label)
	return OS.get_keycode_string(label)


## Primeira tecla da ação, para os avisos na tela.
func key(action: String) -> String:
	for code: int in keys[action]:
		if code != NONE:
			return name_of(code)
	return NAMES[NONE]


func all_keys(action: String) -> String:
	var names: Array[String] = []
	for code: int in keys[action]:
		if code != NONE:
			names.append(name_of(code))
	return (" ou " if names.size() < 3 else " / ").join(names) if names else NAMES[NONE]


## Troca {interact} pela primeira tecla da ação, {crouch+} por todas e {move} pelas quatro direções.
func hint(text: String) -> String:
	if "{move}" in text:
		text = text.replace("{move}", " ".join(["move_forward", "move_left", "move_back", "move_right"].map(key)))
	for action: String in ACTIONS:
		if "{" + action in text:
			text = text.replace("{%s}" % action, key(action)).replace("{%s+}" % action, all_keys(action))
	return text


# --- Vídeo -------------------------------------------------------------------

func set_fov(value: float) -> void:
	fov = clampf(value, FOV_MIN, FOV_MAX)
	video_changed.emit()
	_save()


func set_quality(index: int) -> void:
	quality = index
	_apply_video()
	_save()


func set_render_scale(value: float) -> void:
	render_scale = clampf(value, SCALE_MIN, 1.0)
	_apply_video()
	_save()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply_window()
	video_changed.emit()
	_save()


func set_vsync(on: bool) -> void:
	vsync = on
	_apply_window()
	_save()


## O que depende do mapa (sombras e oclusão) fica em world.gd, que ouve `video_changed`.
func _apply_video() -> void:
	var q := QUALITY[quality]
	var view := get_tree().root
	view.msaa_3d = q.msaa
	view.screen_space_aa = q.smooth
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if render_scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = render_scale
	RenderingServer.directional_shadow_atlas_set_size(q.shadow, true)
	video_changed.emit()


func _apply_window() -> void:
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != fullscreen:
		DisplayServer.window_set_mode(mode)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)


# --- Som ---------------------------------------------------------------------

func set_volume(bus: StringName, value: float) -> void:
	volumes[bus] = clampf(value, 0.0, 1.0)
	_apply_volumes()
	_save()


func _apply_volumes() -> void:
	for bus: StringName in volumes:
		var index := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_mute(index, volumes[bus] <= 0.0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volumes[bus], 0.001)))
