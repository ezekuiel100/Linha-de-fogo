class_name Interactable
extends RefCounted
## Algo que o jogador usa com a tecla E: caixa de munição, explosivo, documentos...

signal used
## Toque curto, quando `tap_action` existe e segurar a tecla faz outra coisa.
signal tapped

var pos: Vector3
var radius: float
## Ação mostrada na tela, como "pegar munição".
var action: String
## Segundos segurando a tecla; 0 = basta apertar.
var hold: float
## Opcional: ação do toque curto, para o que também se usa segurando.
var tap_action := ""
var enabled := true
## Exige linha de visão, para não usar algo através da parede.
var needs_sight := true
## Opcional: devolve um texto quando não dá para usar agora, ou "" quando dá.
var blocked := Callable()


func _init(at: Vector3, reach: float, what: String, hold_time := 0.0) -> void:
	pos = at
	radius = reach
	action = what
	hold = hold_time


func reason() -> String:
	return blocked.call() if blocked.is_valid() else ""


func label() -> String:
	if tap_action != "" and hold > 0.0:
		return "[%s] %s  ·  Segure para %s" % [Settings.key("interact"), tap_action, action]
	return ("[%s] %s" if hold <= 0.0 else "Segure [%s] para %s") % [Settings.key("interact"), action]
