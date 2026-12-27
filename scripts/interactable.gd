class_name Interactable
extends RefCounted
## Algo que o jogador usa com a tecla E: caixa de munição, explosivo, documentos...

signal used

var pos: Vector3
var radius: float
## Ação mostrada na tela, como "pegar munição".
var action: String
## Segundos segurando a tecla; 0 = basta apertar.
var hold: float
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
	return ("[E] %s" if hold <= 0.0 else "Segure [E] para %s") % action
