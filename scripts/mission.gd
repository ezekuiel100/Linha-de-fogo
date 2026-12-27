class_name Mission
extends Node
## Base das missões: acesso à partida e ferramentas comuns.
## Os objetivos de cada uma ficam em desert_mission.gd, plains_mission.gd, jungle_mission.gd e sea_mission.gd.

signal completed
## Fim por outro motivo que não a morte do jogador.
signal failed

## Partida (main.gd), definida antes de entrar na cena.
var main: Node

var _player: Player
var _hud: Hud


func _ready() -> void:
	_player = main.player
	_hud = main.hud
	_begin()


## Prepara os objetivos; o mapa e os personagens já existem.
func _begin() -> void:
	pass


func _add(pos: Vector3, radius: float, action: String, hold: float, done: Callable) -> Interactable:
	var it := Interactable.new(pos, radius, action, hold)
	it.used.connect(done)
	_player.interactables.append(it)
	return it


## O temporizador para junto com o jogo na pausa.
func _after(seconds: float, action: Callable) -> void:
	create_tween().tween_callback(action).set_delay(seconds)
