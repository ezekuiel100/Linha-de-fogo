class_name SoldierBody
extends Node3D
## Modelo de soldado, usado por inimigos e aliados.

const DARK := Color(0.14, 0.14, 0.15)

var legs: Array[Node3D] = []
var torso := Node3D.new()
var arms := Node3D.new()
var muzzle := Marker3D.new()

var _walk_t := 0.0


## `band` é a cor da faixa na cabeça, que diz de que lado ele está.
func _init(cloth: Color, pants: Color, vest: Color, band: Color, rocket := false) -> void:
	var boot := Color(0.12, 0.1, 0.09)
	var gun := Color(0.1, 0.1, 0.11)
	for s: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.12, 0.86, 0)
		add_child(leg)
		Kit.box(leg, Vector3(0.18, 0.72, 0.2), Vector3(0, -0.36, 0), pants)
		Kit.box(leg, Vector3(0.19, 0.15, 0.3), Vector3(0, -0.785, -0.04), boot)
		legs.append(leg)
	torso.position.y = 0.86
	add_child(torso)
	Kit.box(torso, Vector3(0.44, 0.58, 0.25), Vector3(0, 0.29, 0), cloth)
	Kit.box(torso, Vector3(0.47, 0.38, 0.32), Vector3(0, 0.33, 0), vest)
	for i in 3:
		Kit.box(torso, Vector3(0.11, 0.15, 0.06), Vector3(-0.14 + i * 0.14, 0.24, -0.18), vest.lightened(0.1))
	Kit.box(torso, Vector3(0.15, 0.12, 0.15), Vector3(0, 0.6, 0), DARK)
	# Cabeça: balaclava, faixa e olhos
	Kit.box(torso, Vector3(0.24, 0.28, 0.26), Vector3(0, 0.76, 0), DARK)
	Kit.box(torso, Vector3(0.19, 0.06, 0.02), Vector3(0, 0.79, -0.13), Color(0.75, 0.56, 0.43))
	Kit.box(torso, Vector3(0.26, 0.06, 0.28), Vector3(0, 0.87, 0), band)

	arms.position = Vector3(0, 0.5, 0)
	torso.add_child(arms)
	arms.add_child(muzzle)
	Kit.box(arms, Vector3(0.13, 0.13, 0.42), Vector3(0.25, -0.03, -0.16), cloth, Vector3(0, 0.25, 0))
	Kit.box(arms, Vector3(0.13, 0.13, 0.6), Vector3(-0.17, -0.03, -0.27), cloth, Vector3(0, -0.5, 0))
	if rocket:
		Kit.cylinder(arms, 0.07, 0.07, 1.25, Vector3(0.16, 0.16, -0.2), Color(0.3, 0.33, 0.22), Vector3(PI / 2.0, 0, 0), 7)
		Kit.cylinder(arms, 0.02, 0.09, 0.34, Vector3(0.16, 0.16, -0.95), Color(0.42, 0.27, 0.15), Vector3(-PI / 2.0, 0, 0), 7)
		muzzle.position = Vector3(0.16, 0.16, -1.15)
		return
	Kit.box(arms, Vector3(0.05, 0.09, 0.62), Vector3(0.1, 0.03, -0.4), gun)
	Kit.box(arms, Vector3(0.025, 0.025, 0.25), Vector3(0.1, 0.045, -0.82), gun)
	Kit.box(arms, Vector3(0.04, 0.2, 0.07), Vector3(0.1, -0.08, -0.45), gun, Vector3(-0.25, 0, 0))
	Kit.box(arms, Vector3(0.05, 0.1, 0.2), Vector3(0.1, 0.0, -0.05), Color(0.42, 0.27, 0.15))
	muzzle.position = Vector3(0.1, 0.045, -0.96)


## Passada conforme a velocidade; os braços vão para o ângulo pedido.
func animate(speed: float, arm_angle: float, delta: float) -> void:
	_walk_t += speed * delta * 2.6
	var swing := sin(_walk_t) * clampf(speed / 3.0, 0.0, 1.0) * 0.75
	legs[0].rotation.x = swing
	legs[1].rotation.x = -swing
	torso.position.y = 0.86 + absf(cos(_walk_t)) * 0.03 * clampf(speed, 0.0, 1.0)
	arms.rotation.x = lerp_angle(arms.rotation.x, arm_angle, 1.0 - exp(-10.0 * delta))
