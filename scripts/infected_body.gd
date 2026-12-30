class_name InfectedBody
extends Node3D
## As articulações permanecem as mesmas durante a mutação. O centro do peito
## abre e acende quando o Paciente Zero prepara um golpe.
const CLOTH := Color("636341")
const BOOT := Color("20232a")
const SKIN := Color("a39e86")
const PLATE := Color("353341")
const AMBER := Color("ff9f1f")
const BAND := Color("c22e28")

var spine := Node3D.new()
var head := Node3D.new()
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var hit := preload("res://scripts/hit_reaction.gd").new(self, spine, head, legs, knees)
var hands: Array[Node3D] = []
var growth := Node3D.new()
var fissures: Array[MeshInstance3D] = []
var heart: MeshInstance3D
var jaw: MeshInstance3D
var time := 0.0
var stride := 0.0


func _init(stage: int) -> void:
	var heavy := stage in [Infected.Stage.BRUTE, Infected.Stage.ZERO]
	var zero := stage == Infected.Stage.ZERO
	var chest_width := 0.74 if heavy else 0.44
	add_child(spine)
	spine.position.y = 0.86
	spine.add_child(growth)
	Kit.box(spine, Vector3(chest_width, 0.62, 0.29), Vector3.UP * 0.3, CLOTH)
	Kit.box(spine, Vector3(chest_width + 0.03, 0.4, 0.34), Vector3.UP * 0.36, BOOT)
	for i in [-1, 0, 1]:
		Kit.box(spine, Vector3(0.11, 0.16, 0.08), Vector3(i * 0.14, 0.22, -0.19), PLATE)
	spine.add_child(head)
	head.position = Vector3(0, 0.71, -0.04)
	Kit.box(head, Vector3(0.29, 0.27, 0.31), Vector3.UP * 0.06, SKIN)
	Kit.box(head, Vector3(0.31, 0.075, 0.33), Vector3.UP * 0.145, BAND)
	jaw = Kit.box(head, Vector3(0.14, 0.064, 0.04), Vector3(0, -0.036, -0.149), BOOT)
	for s in [-1, 1]:
		var eye := Kit.box(head, Vector3(0.074, 0.038, 0.03), Vector3(0.077 * s, 0.063, -0.155), AMBER)
		eye.material_override = Kit.mat(AMBER, 2.6)
		var leg := Node3D.new()
		leg.position = Vector3(s * (0.18 if heavy else 0.117), 0.86, 0)
		add_child(leg)
		legs.append(leg)
		var knee := SoldierBody.add_knee(leg, CLOTH)
		knees.append(knee)
		Kit.box(knee, Vector3(0.2, 0.15, 0.32), Vector3(0, -0.38, -0.05), BOOT)
		if heavy:
			leg.scale = Vector3(1.5, 1, 1.3)
			Kit.box(leg, Vector3(0.21, 0.16, 0.13), Vector3(0, -0.39, -0.1), PLATE, Vector3(0.24, 0, s * 0.12))
			Kit.box(leg, Vector3(0.02, 0.27, 0.035), Vector3(0, -0.57, -0.13), AMBER, Vector3(-0.22, 0, s * 0.2)).material_override = Kit.mat(AMBER, 1.7)
		var arm := Node3D.new()
		hands.append(arm)
		arm.position = Vector3(s * (chest_width / 2 + 0.09), 0.49, 0)
		spine.add_child(arm)
		Kit.box(arm, Vector3(0.16, 0.32, 0.2), Vector3.DOWN * 0.11, CLOTH)
		Kit.box(arm, Vector3(0.14, 0.37, 0.15), Vector3(0, -0.42, -0.08), SKIN, Vector3(0.42, 0, 0))
		for k in [-1, 1]:
			Kit.box(arm, Vector3(0.04, 0.19, 0.055), Vector3(k * 0.058, -0.66, -0.2), SKIN, Vector3(0.77, 0, 0))
		for j in 2:
			var plate := Kit.box(growth, Vector3(0.14, 0.26, 0.25), Vector3(s * (chest_width / 2 - 0.04), 0.46 + j * 0.13, 0.12), PLATE, Vector3(-0.45, 0, -s * 0.37))
			plate.scale *= 1.2 if heavy else 0.7
		if stage in [Infected.Stage.WALKER, Infected.Stage.RUNNER]:
			# A crista nasce junto à ombreira e deixa a cabeça livre para a mira.
			var ridge := Node3D.new()
			growth.add_child(ridge)
			ridge.position = Vector3(s * 0.21, 0.49, 0.02)
			ridge.rotation = Vector3(0.42, 0, -s * 0.65)
			Kit.cylinder(ridge, 0.01, 0.13, 0.52, Vector3.UP * 0.2, PLATE, Vector3.ZERO, 5)
			Kit.cylinder(ridge, 0.01, 0.09, 0.31, Vector3(s * 0.14, 0.09, 0.02), BOOT, Vector3(0.25, 0, -s * 0.62), 5)
			var fissure := Kit.cylinder(ridge, 0.006, 0.04, 0.32, Vector3(0, 0.15, -0.09), BAND, Vector3(0.2, 0, 0), 4)
			fissure.material_override = Kit.mat(Color("ff571f"), 1.7)
			fissures.append(fissure)
		if heavy and (zero or s < 0):
			arm.scale = Vector3(1.6, 1.35, 1.6)
			Kit.box(arm, Vector3(0.35, 0.29, 0.39), Vector3(0.04 * s, 0.06, 0), Color("494659"), Vector3(-0.25, s * 0.25, -s * 0.29))
			for j in 3:
				Kit.box(arm, Vector3(0.25, 0.28, 0.32), Vector3(0, -j * 0.22, -j * 0.045), PLATE, Vector3(0.38, j * 0.24, 0.18 * s))
			var crack := Kit.box(arm, Vector3(0.024, 0.22, 0.03), Vector3(0, -0.17, -0.23), AMBER, Vector3(0.38, 0, s * 0.45))
			crack.material_override = Kit.mat(AMBER, 2.3)
	if stage == Infected.Stage.SOLDIER:
		Kit.cylinder(head, 0.16, 0.21, 0.16, Vector3.UP * 0.2, BOOT)
		Kit.box(spine, Vector3(0.47, 0.38, 0.09), Vector3(0, 0.34, -0.2), PLATE)
	if zero or stage == Infected.Stage.SCREAMER:
		heart = Kit.cylinder(spine, 0.09, 0.15, 0.25, Vector3(0, 0.44 if zero else 0.6, -0.21), AMBER, Vector3.ZERO, 5)
		heart.material_override = Kit.mat(AMBER, 3.4)
	if zero:
		for s in [-1, 1]:
			Kit.box(spine, Vector3(0.24, 0.22, 0.19), Vector3(s * 0.24, 0.43, -0.15), PLATE, Vector3(0.25, 0, -s * 0.32))
			Kit.box(spine, Vector3(0.18, 0.021, 0.02), Vector3(s * 0.25, 0.43, -0.26), AMBER, Vector3(0, 0, -s * 0.32)).material_override = Kit.mat(AMBER, 2.3)
			Kit.box(spine, Vector3(0.21, 0.03, 0.02), Vector3(s * 0.18, 0.31, 0.19), AMBER, Vector3(0, 0, s * 0.57)).material_override = Kit.mat(AMBER, 2.1)
		World.Night.light(spine, Vector3(0, 0.66, -0.66), Color("ff833c"), 3, 1.25)
		for i in 5:
			Kit.cylinder(spine, 0.01, 0.14, 0.74, Vector3((i - 2) * 0.19, 0.73, 0.23), PLATE, Vector3(0.69, 0, (2 - i) * 0.35), 5)
	growth.visible = stage != Infected.Stage.WALKER


func pose(delta: float, stage: int, speed: float, windup: float, turning: float, swing: float) -> void:
	time += delta
	stride += delta * minf(speed * 2.3, 13)
	var run := stage == Infected.Stage.RUNNER
	var low := stage == Infected.Stage.CRAWLER
	var yell := stage == Infected.Stage.SCREAMER and windup > 0
	var lift := minf(windup, 0.7) if yell else windup
	var step := sin(stride) * minf(speed / 4, 1)
	spine.position.y = 0.33 if low else 0.86 + absf(step) * 0.048 - turning * 0.36
	spine.rotation.x = (-1.15 if low else -0.52 if run else -0.12) + lift * 0.27 - turning * 0.35 - swing * 0.34
	spine.rotation.z = 0.055 * sin(time * 2.1) + turning * 0.15 * sin(time * 33)
	head.rotation.x = 0.9 if low or yell else 0.26 if run else 0.03
	head.rotation.z = 0.24 if stage == Infected.Stage.WALKER else 0.0
	jaw.scale.y = 2.5 if yell else 1.0
	for i in 2:
		var s := 2 * i - 1
		legs[i].position.y = spine.position.y
		legs[i].rotation.x = -1.21 if low else step * s * 0.76 + turning * s * 0.9
		hands[i].rotation.x = (1.75 if low else 0.42 if run else 0.58) - step * s * 0.59 + lift * 1.9 + swing
		hands[i].rotation.z = s * (0.21 + (0.7 if yell else 0.0))
	if hit.active():
		spine.rotation.y = 0
		head.rotation.y = 0
		var kick := hit.pose(delta)
		hands[0].rotation.x += kick * 0.6
		hands[1].rotation.x += kick * 0.25
	if growth.visible and not fissures.is_empty():
		var pulse := 1.0 + turning * (0.6 + 0.55 * sin(time * 13))
		for fissure in fissures:
			fissure.scale = Vector3(pulse, 1, pulse)
	if heart:
		var size := 1.3 if windup > 0 or swing > 0 else 0.38
		heart.scale = Vector3.ONE * (1.6 + 0.3 * sin(time * 19) if yell else size)
