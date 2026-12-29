extends Node
## Autoload: preferências e estado que sobrevive ao reinício da missão.

signal show_fps_changed(on: bool)

const CONFIG_PATH := "user://config.cfg"
## Valor de `mission` quando o jogador está no porta-aviões, e não em uma missão.
const BASE := -1
const Plan := preload("res://scripts/operation_plan.gd")
## Só existe durante uma missão preparada na base e suas tentativas.
var operation: Plan
## Consumido na primeira carga do destino. Recomeçar a missão não repete a viagem.
var arrival: Plan
var start_on_carrier := false

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_ENEMY := 4
const LAYER_LIMIT := 8
const LAYER_VEHICLE := 16
## Obstáculos que param um tanque: tudo do mundo, menos o próprio terreno.
const LAYER_SOLID := 32
const LAYER_GROUND := 64
## Copas das árvores: tapam a visão e param tiros e helicópteros, mas não quem está no chão.
const LAYER_CANOPY := 128
const LAYER_SQUAD := 256
const LAYER_CIVILIAN := 512
const LAYER_SIGHT := LAYER_WORLD | LAYER_CANOPY

var sensitivity := 1.0
## Contador de quadros por segundo no canto da tela.
var show_fps := false
## Legendas dos inimigos e do rádio aliado.
var captions := true
## Missão escolhida, como posição em MissionList.ALL, ou BASE.
var mission := BASE
## O período acompanha a missão até a próxima escolha no menu.
var night := false
## Mostra a lista de missões; falso quando uma já foi escolhida.
var show_title := true
var briefing_seen := false
## Arma principal escolhida, como posição em Gun.PRIMARIES.
var primary := 0
## Peças montadas em cada arma: ver gun_mods.gd.
var mods := {}
## Dificuldade, como posição em Career.LEVELS.
var difficulty := 1
## Ligado pelos testes automáticos: não prende o mouse nem mostra o menu inicial.
var testing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	testing = "--test" in OS.get_cmdline_user_args()
	# As outras teclas podem ser trocadas e ficam em settings.gd.
	_key("pause", KEY_ESCAPE)
	_key("fullscreen", KEY_F11)
	_key("show_fps", KEY_F3)

	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		sensitivity = clampf(cfg.get_value("controles", "sensibilidade", 1.0), 0.2, 3.0)
		show_fps = bool(cfg.get_value("video", "mostrar_fps", false))
		# Os testes contam com o fuzil e com as legendas.
		if not testing:
			captions = bool(cfg.get_value("audio", "legendas", true))
			primary = int(cfg.get_value("equipamento", "arma", 0))
			mods = cfg.get_value("equipamento", "pecas", {})
			difficulty = clampi(int(cfg.get_value("jogo", "dificuldade", 1)), 0, Career.LEVELS.size() - 1)
	# Os robôs medem cada dificuldade com --nivel=0 a 3.
	for arg in OS.get_cmdline_user_args():
		if testing and arg.begins_with("--nivel="):
			difficulty = clampi(int(arg.trim_prefix("--nivel=")), 0, Career.LEVELS.size() - 1)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		Settings.set_fullscreen(DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif event.is_action_pressed("show_fps"):
		set_show_fps(not show_fps)


func set_show_fps(on: bool) -> void:
	show_fps = on
	save_config()
	show_fps_changed.emit(on)


func set_captions(on: bool) -> void:
	captions = on
	if not testing:
		save_config()


func set_primary(index: int) -> void:
	primary = index
	# Os testes rodam ao mesmo tempo e dividem o arquivo de preferências.
	if not testing:
		save_config()


func set_difficulty(index: int) -> void:
	difficulty = index
	if not testing:
		save_config()


## Regras da dificuldade atual: ver Career.LEVELS.
func level() -> Dictionary:
	return Career.LEVELS[difficulty]


func at_base() -> bool:
	return mission == BASE


## Monta uma peça na arma `index`; vale também para as missões.
func set_mod(index: int, slot: String, part: int) -> void:
	var fitted: Dictionary = mods.get_or_add(index, {})
	fitted[slot] = part
	if not testing:
		save_config()


func save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value("controles", "sensibilidade", sensitivity)
	cfg.set_value("video", "mostrar_fps", show_fps)
	if not testing:
		cfg.set_value("audio", "legendas", captions)
		cfg.set_value("equipamento", "arma", primary)
		cfg.set_value("equipamento", "pecas", mods)
		cfg.set_value("jogo", "dificuldade", difficulty)
	cfg.save(CONFIG_PATH)


func capture_mouse(on: bool) -> void:
	if testing:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func _key(action: String, code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	InputMap.add_action(action)
	InputMap.action_add_event(action, e)
