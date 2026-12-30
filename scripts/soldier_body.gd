class_name SoldierBody
extends Node3D
## Modelo de soldado, usado por inimigos e aliados.

const DARK := Color(0.14, 0.14, 0.15)
const GUN := Color(0.1, 0.1, 0.11)
const STEEL := Color(0.36, 0.38, 0.4)
## Lente da luneta do atirador de elite, em relação aos braços.
const SCOPE := Vector3(0.1, 0.13, -0.55)

var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var torso := Node3D.new()
var head := Node3D.new()
var arms := Node3D.new()
var muzzle := Marker3D.new()
var hit := preload("res://scripts/hit_reaction.gd").new(self, torso, head, legs, knees)

## Fuzil do soldado comum; os outros tipos não o guardam.
var _rifle: Node3D
var _launcher: Node3D
## Submetralhadora do especialista aliado.
var _smg: Node3D
## Munição que o municiador leva ao canhão.
var _shell: Node3D
var _pants: Color
var _walk_t := 0.0
## Braço esquerdo do oficial, que leva o rádio ao ouvido.
var _radio_arm: Node3D
var _radio_light: MeshInstance3D


## O capacete e as ombreiras identificam a equipe mesmo de costas ou com mochila.
static func ally(kind: int) -> SoldierBody:
	var blue := Color("298ed1")
	var body := SoldierBody.new(Color("65869a"), Color("42596b"), Color("233c54"), blue, kind, true)
	Kit.cylinder(body.head, 0.16, 0.215, 0.16, Vector3(0, 0.3, 0), blue)
	Kit.cylinder(body.head, 0.23, 0.23, 0.035, Vector3(0, 0.23, 0), Color("203548"))
	Kit.box(body.head, Vector3(0.075, 0.035, 0.33), Vector3(0, 0.376, 0), Color("daf4ff"))
	return body


## O mesmo equipamento acompanha o modelo na ilha, na viagem e em combate.
func equip_squad(item: String, medic: bool) -> void:
	Kit.box(arms, Vector3(0.15, 0.15, 0.105), Vector3(0.27, -0.03, -0.09), Color("359fe9"))
	if medic:
		Kit.box(torso, Vector3(0.36, 0.38, 0.16), Vector3(0, 0.3, 0.22), Color("37463e"))
		for size: Vector3 in [Vector3(0.21, 0.065, 0.02), Vector3(0.065, 0.21, 0.02)]:
			Kit.box(torso, size, Vector3(0, 0.3, 0.31), Color("83ffc2"))
	match item:
		"colete":
			Kit.box(torso, Vector3(0.5, 0.42, 0.06), Vector3(0, 0.28, -0.22), Color("354752"))
			for side: int in [-1, 1]:
				Kit.box(torso, Vector3(0.08, 0.3, 0.34), Vector3(side * 0.25, 0.22, 0), Color("354752"))
		"curativo", "bolsa":
			var side := -1.0 if item == "bolsa" else 1.0
			var pouch := Kit.box(torso, Vector3(0.12, 0.17, 0.22), Vector3(side * 0.27, 0.07, 0), Color("386055"))
			if item == "bolsa":
				pouch.scale *= 1.35
			for size: Vector3 in [Vector3(0.01, 0.035, 0.12), Vector3(0.01, 0.12, 0.035)]:
				Kit.box(pouch, size, Vector3(side * 0.065, 0, 0), Color("bdffdd"))
		"luneta":
			Kit.cylinder(arms, 0.055, 0.032, 0.14, SCOPE, GUN, Vector3(-PI / 2, 0, 0), 10)
			Kit.cylinder(arms, 0.045, 0.045, 0.01, SCOPE + Vector3.FORWARD * 0.07, Color("66cada"), Vector3(PI / 2, 0, 0), 10)
		"suporte":
			for x: float in [-0.18, 0.18]:
				Kit.cylinder(torso, 0.062, 0.062, 0.8, Vector3(x, 0.32, 0.24), Color("495432"))
				for y: float in [0.1, 0.53]:
					Kit.cylinder(torso, 0.068, 0.068, 0.055, Vector3(x, y, 0.24), DARK)


func _add_shoulders(color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		Kit.box(torso, Vector3(0.13, 0.15, 0.32), Vector3(side * 0.25, 0.49, 0), color)


## Mesma articulação para soldados e infectados. A bota e a caneleira seguem a canela.
static func add_knee(leg: Node3D, pants: Color) -> Node3D:
	Kit.box(leg, Vector3(0.18, 0.42, 0.2), Vector3(0, -0.21, 0), pants)
	var knee := Node3D.new()
	knee.position.y = -0.4
	leg.add_child(knee)
	Kit.box(knee, Vector3(0.18, 0.34, 0.2), Vector3(0, -0.15, 0), pants)
	return knee


## `band` é a cor da faixa na cabeça, que diz de que lado ele está.
func _init(cloth: Color, pants: Color, vest: Color, band: Color, kind := Enemy.Kind.SOLDIER, allied := false) -> void:
	_pants = pants
	var boot := Color(0.12, 0.1, 0.09)
	for s: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.12, 0.86, 0)
		add_child(leg)
		var knee := add_knee(leg, pants)
		Kit.box(knee, Vector3(0.19, 0.15, 0.3), Vector3(0, -0.385, -0.04), boot)
		legs.append(leg)
		knees.append(knee)
	torso.position.y = 0.86
	add_child(torso)
	Kit.box(torso, Vector3(0.44, 0.58, 0.25), Vector3(0, 0.29, 0), cloth)
	Kit.box(torso, Vector3(0.47, 0.38, 0.32), Vector3(0, 0.33, 0), vest)
	for i in 3:
		Kit.box(torso, Vector3(0.11, 0.15, 0.06), Vector3(-0.14 + i * 0.14, 0.24, -0.18), vest.lightened(0.1))
	Kit.box(torso, Vector3(0.15, 0.12, 0.15), Vector3(0, 0.6, 0), DARK)
	# Cabeça: balaclava, faixa e olhos
	head.position.y = 0.62
	torso.add_child(head)
	Kit.box(head, Vector3(0.24, 0.28, 0.26), Vector3(0, 0.14, 0), DARK)
	Kit.box(head, Vector3(0.19, 0.06, 0.02), Vector3(0, 0.17, -0.13), Color(0.75, 0.56, 0.43))
	Kit.box(head, Vector3(0.26, 0.06, 0.28), Vector3(0, 0.25, 0), band)

	if kind != Enemy.Kind.HEAVY:
		_add_shoulders(band)
	arms.position = Vector3(0, 0.5, 0)
	torso.add_child(arms)
	arms.add_child(muzzle)
	if kind == Enemy.Kind.OFFICER:
		_build_officer(cloth, band)
		return
	Kit.box(arms, Vector3(0.13, 0.13, 0.42), Vector3(0.25, -0.03, -0.16), cloth, Vector3(0, 0.25, 0))
	Kit.box(arms, Vector3(0.13, 0.13, 0.6), Vector3(-0.17, -0.03, -0.27), cloth, Vector3(0, -0.5, 0))
	match kind:
		Enemy.Kind.ROCKET:
			_build_launcher()
		Enemy.Kind.SNIPER:
			_build_sniper(cloth, vest, allied)
		Enemy.Kind.HEAVY:
			_build_heavy(band)
		_:
			_build_rifle()


func _build_rifle() -> void:
	_rifle = Node3D.new()
	arms.add_child(_rifle)
	Kit.box(_rifle, Vector3(0.05, 0.09, 0.62), Vector3(0.1, 0.03, -0.4), GUN)
	Kit.box(_rifle, Vector3(0.025, 0.025, 0.25), Vector3(0.1, 0.045, -0.82), GUN)
	Kit.box(_rifle, Vector3(0.04, 0.2, 0.07), Vector3(0.1, -0.08, -0.45), GUN, Vector3(-0.25, 0, 0))
	Kit.box(_rifle, Vector3(0.05, 0.1, 0.2), Vector3(0.1, 0.0, -0.05), Color(0.42, 0.27, 0.15))
	muzzle.position = Vector3(0.1, 0.045, -0.96)


## Passa o fuzil para as costas, liberando as mãos, ou de volta para elas.
func sling(on: bool) -> void:
	if _rifle == null:
		return
	_rifle.reparent(torso if on else arms, false)
	_rifle.transform = Transform3D(Basis(Vector3.BACK, 0.5) * Basis(Vector3.RIGHT, PI / 2.0),
		Vector3(0.13, -0.11, 0.25)) if on else Transform3D.IDENTITY


## Joelhos para a frente, no assento do canhão. Chamar depois de animate(), que o desfaz.
func ride_seat() -> void:
	for leg in legs:
		leg.rotation.x = 1.2


func carry_shell(on: bool) -> void:
	if on and _shell == null:
		_shell = Node3D.new()
		arms.add_child(_shell)
		Kit.cylinder(_shell, 0.06, 0.06, 0.42, Vector3(0.08, 0.05, -0.55), Color(0.72, 0.56, 0.24), Vector3(0, 0, PI / 2.0), 8)
		Kit.cylinder(_shell, 0.0, 0.055, 0.2, Vector3(-0.23, 0.05, -0.55), DARK, Vector3(0, 0, PI / 2.0), 8)
	if _shell:
		_shell.visible = on


func _build_launcher() -> void:
	_launcher = Node3D.new()
	arms.add_child(_launcher)
	Kit.cylinder(_launcher, 0.07, 0.07, 1.25, Vector3(0.16, 0.16, -0.2), Color(0.3, 0.33, 0.22), Vector3(PI / 2.0, 0, 0), 7)
	Kit.cylinder(_launcher, 0.02, 0.09, 0.34, Vector3(0.16, 0.16, -0.95), Color(0.42, 0.27, 0.15), Vector3(-PI / 2.0, 0, 0), 7)
	muzzle.position = Vector3(0.16, 0.16, -1.15)


## Passa o lança-foguetes para as costas e empunha a submetralhadora, ou o contrário.
func use_smg(on: bool) -> void:
	if _smg == null:
		_smg = Node3D.new()
		arms.add_child(_smg)
		Kit.box(_smg, Vector3(0.05, 0.1, 0.36), Vector3(0.1, 0.03, -0.42), GUN)
		Kit.box(_smg, Vector3(0.028, 0.028, 0.12), Vector3(0.1, 0.045, -0.66), GUN)
		Kit.box(_smg, Vector3(0.035, 0.24, 0.05), Vector3(0.1, -0.12, -0.46), GUN)
	_smg.visible = on
	_launcher.reparent(torso if on else arms, false)
	_launcher.transform = Transform3D(Basis(Vector3.BACK, 0.4) * Basis(Vector3.RIGHT, PI / 2.0),
		Vector3(-0.07, 0.1, 0.12)) if on else Transform3D.IDENTITY
	muzzle.position = Vector3(0.1, 0.045, -0.74) if on else Vector3(0.16, 0.16, -1.15)


## Capuz, capa de camuflagem e fuzil comprido com luneta.
func _build_sniper(cloth: Color, vest: Color, allied: bool) -> void:
	if not allied:
		Kit.box(head, Vector3(0.32, 0.2, 0.34), Vector3(0, 0.28, 0.02), cloth)
	Kit.box(head, Vector3(0.32, 0.36, 0.1), Vector3(0, 0.12, 0.16), cloth)
	Kit.box(torso, Vector3(0.52, 0.8, 0.07), Vector3(0, 0.2, 0.19), vest, Vector3(-0.12, 0, 0))
	for i in 5:
		Kit.box(torso, Vector3(0.1, 0.22, 0.05), Vector3(-0.2 + i * 0.1, -0.22 - (i % 2) * 0.07, 0.25),
			cloth if i % 2 == 0 else vest)
	Kit.box(arms, Vector3(0.05, 0.09, 0.7), Vector3(0.1, 0.02, -0.38), vest.darkened(0.2))
	Kit.box(arms, Vector3(0.03, 0.03, 0.7), Vector3(0.1, 0.045, -1.05), GUN)
	Kit.box(arms, Vector3(0.05, 0.05, 0.1), Vector3(0.1, 0.045, -1.42), GUN)
	Kit.cylinder(arms, 0.03, 0.03, 0.34, Vector3(0.1, 0.13, -0.36), GUN, Vector3(PI / 2.0, 0, 0), 7)
	muzzle.position = Vector3(0.1, 0.045, -1.5)


## Placas de aço na frente, capacete com viseira e metralhadora. As costas ficam sem placa.
func _build_heavy(band: Color) -> void:
	scale = Vector3.ONE * 1.12
	Kit.box(torso, Vector3(0.6, 0.52, 0.1), Vector3(0, 0.33, -0.2), STEEL)
	Kit.box(torso, Vector3(0.44, 0.22, 0.08), Vector3(0, -0.02, -0.18), STEEL.darkened(0.15))
	Kit.box(torso, Vector3(0.5, 0.1, 0.12), Vector3(0, 0.6, -0.17), STEEL.darkened(0.15))
	Kit.box(torso, Vector3(0.3, 0.05, 0.02), Vector3(0, 0.45, -0.26), band)
	for s: float in [-1.0, 1.0]:
		Kit.box(torso, Vector3(0.2, 0.16, 0.3), Vector3(s * 0.32, 0.53, -0.02), band, Vector3(0, 0, -s * 0.2))
		Kit.box(legs[0 if s < 0.0 else 1], Vector3(0.2, 0.34, 0.06), Vector3(0, -0.2, -0.13), STEEL.darkened(0.1))
		Kit.box(knees[0 if s < 0.0 else 1], Vector3(0.19, 0.24, 0.06), Vector3(0, -0.16, -0.13), STEEL.darkened(0.1))
	# Tanque de munição nas costas: o ponto fraco se reconhece de longe.
	Kit.box(torso, Vector3(0.36, 0.42, 0.18), Vector3(0, 0.32, 0.24), Color(0.45, 0.4, 0.2))
	# Capacete por cima da faixa e viseira escura
	Kit.box(head, Vector3(0.33, 0.2, 0.36), Vector3(0, 0.28, 0.01), STEEL)
	Kit.box(head, Vector3(0.33, 0.24, 0.12), Vector3(0, 0.12, 0.14), STEEL)
	Kit.box(head, Vector3(0.28, 0.09, 0.03), Vector3(0, 0.17, -0.15), Color(0.08, 0.1, 0.13))
	Kit.box(arms, Vector3(0.11, 0.14, 0.66), Vector3(0.1, -0.02, -0.42), GUN)
	Kit.cylinder(arms, 0.045, 0.045, 0.5, Vector3(0.1, 0.01, -0.95), GUN.lightened(0.12), Vector3(PI / 2.0, 0, 0), 7)
	Kit.cylinder(arms, 0.13, 0.13, 0.16, Vector3(0.1, -0.16, -0.42), Color(0.3, 0.32, 0.22), Vector3(0, 0, PI / 2.0), 9)
	muzzle.position = Vector3(0.1, 0.01, -1.24)


## Boina, dragonas douradas, pistola e rádio de campanha nas costas.
func _build_officer(cloth: Color, band: Color) -> void:
	var gold := Color(0.9, 0.7, 0.25)
	Kit.box(head, Vector3(0.34, 0.09, 0.34), Vector3(0.03, 0.31, 0), band, Vector3(0, 0, -0.14))
	Kit.box(head, Vector3(0.06, 0.06, 0.02), Vector3(-0.06, 0.3, -0.18), gold)
	for s: float in [-1.0, 1.0]:
		Kit.box(torso, Vector3(0.14, 0.03, 0.2), Vector3(s * 0.18, 0.595, 0), gold)
	Kit.box(torso, Vector3(0.46, 0.2, 0.27), Vector3(0, -0.06, 0), cloth)
	Kit.box(torso, Vector3(0.34, 0.42, 0.17), Vector3(0, 0.34, 0.23), Color(0.22, 0.26, 0.18))
	Kit.cylinder(torso, 0.008, 0.014, 1.0, Vector3(0.12, 1.02, 0.25), GUN, Vector3.ZERO, 5)
	_radio_light = Kit.box(torso, Vector3.ONE * 0.05, Vector3(0.12, 1.54, 0.25), Color.RED)
	_radio_light.material_override = Kit.mat(Color(1, 0.1, 0.05), 5.0)
	_radio_light.visible = false

	Kit.box(arms, Vector3(0.13, 0.13, 0.6), Vector3(0.22, -0.03, -0.27), cloth, Vector3(0, 0.12, 0))
	Kit.box(arms, Vector3(0.04, 0.06, 0.24), Vector3(0.18, 0.05, -0.64), GUN)
	Kit.box(arms, Vector3(0.04, 0.13, 0.06), Vector3(0.18, -0.03, -0.57), GUN)
	muzzle.position = Vector3(0.18, 0.06, -0.78)

	_radio_arm = Node3D.new()
	_radio_arm.position = Vector3(-0.27, 0.5, 0)
	_radio_arm.rotation.x = -1.4
	torso.add_child(_radio_arm)
	Kit.box(_radio_arm, Vector3(0.12, 0.12, 0.36), Vector3(0, 0, -0.15), cloth)
	var fore := Node3D.new()
	fore.position = Vector3(0, 0, -0.3)
	_radio_arm.add_child(fore)
	Kit.box(fore, Vector3(0.11, 0.3, 0.11), Vector3(0.02, 0.12, 0.03), cloth, Vector3(0.35, 0, -0.15))
	Kit.box(fore, Vector3(0.07, 0.2, 0.07), Vector3(0.07, 0.3, 0.11), GUN, Vector3(0.2, 0, 0))


## Leva o rádio ao ouvido e pisca a luz da antena enquanto o oficial transmite.
func use_radio(on: bool, delta: float) -> void:
	_radio_arm.rotation.x = lerp_angle(_radio_arm.rotation.x, 0.0 if on else -1.4, 1.0 - exp(-8.0 * delta))
	_radio_light.visible = on and Engine.get_physics_frames() / 12 % 2 == 0


## Senta com os joelhos dobrados e a arma baixa. A origem passa a ser o assento.
func sit() -> void:
	for leg in legs:
		for part in leg.get_children():
			part.queue_free()
		leg.position.y = 0.09
		leg.rotation = Vector3.ZERO
		Kit.box(leg, Vector3(0.18, 0.18, 0.5), Vector3(0, 0, -0.2), _pants)
		Kit.box(leg, Vector3(0.17, 0.42, 0.18), Vector3(0, -0.24, -0.38), _pants)
		Kit.box(leg, Vector3(0.19, 0.13, 0.3), Vector3(0, -0.48, -0.43), Color(0.12, 0.1, 0.09))
	torso.position.y = 0.06
	arms.rotation.x = -0.6


## Passada conforme a velocidade; os braços vão para o ângulo pedido.
func animate(speed: float, arm_angle: float, delta: float) -> void:
	_walk_t += speed * delta * 2.6
	var swing := sin(_walk_t) * clampf(speed / 3.0, 0.0, 1.0) * 0.75
	legs[0].rotation.x = swing
	legs[1].rotation.x = -swing
	torso.position.y = 0.86 + absf(cos(_walk_t)) * 0.03 * clampf(speed, 0.0, 1.0)
	arms.rotation.x = lerp_angle(arms.rotation.x, arm_angle, 1.0 - exp(-10.0 * delta))
	if hit.active():
		torso.rotation = Vector3.ZERO
		head.rotation = Vector3.ZERO
		for leg in legs:
			leg.position.y = 0.86
		var kick := hit.pose(delta)
		arms.rotation.z = hit.side * 0.45 * kick
