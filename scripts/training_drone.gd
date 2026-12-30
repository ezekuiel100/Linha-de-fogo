class_name TrainingDrone
extends ArmorAI
## Alvo voador do treino: dá voltas largas em torno de um ponto e não atira.

var center := Vector3.ZERO
var circle := 170.0
## 1 ou -1: para que lado gira.
var way := 1.0


func _physics_process(_delta: float) -> void:
	if not armor.alive:
		queue_free()
		return
	var jet := armor as Jet
	var out := jet.global_position - center
	var flat := Vector3(out.x, 0, out.z)
	var ahead := flat.normalized().cross(Vector3.UP) * way
	var wish := ahead - flat.normalized() * clampf((flat.length() - circle) / circle, -0.9, 0.9)
	jet.wish_dir = (wish + Vector3.UP * clampf(-out.y / 140.0, -0.4, 0.4)).normalized()
	jet.throttle = 0.0
	jet.slide = 0.0
