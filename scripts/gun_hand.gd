extends Node3D
## A origem é o centro do punho da arma. Os dedos fecham pela frente (-Z).
## A luva acompanha a peça manipulada e a manga aponta para o cotovelo.

const LEATHER := Color("493d31")
const FABRIC := Color("806848")
const PAD := Color("ab905e")
const RUBBER := Color("282928")
const CLOTH := Color("5d6545")
const ALONG := Vector3(PI / 2, 0, 0)

var rest: Transform3D
var index := Node3D.new()
var _sleeve := Node3D.new()
var _side: float


func _init(side: float, at: Vector3, angle: float) -> void:
	_side = side
	rest = Transform3D(Basis(Vector3.RIGHT, angle), at)
	transform = rest
	# Dorso chanfrado e reforços sobre as juntas.
	var palm := Vector3(side * 0.029, 0, 0)
	Kit.loft(self, [Kit.hexagon(-0.044, 0.012, 0.035), Kit.hexagon(-0.021, 0.023, 0.046),
		Kit.hexagon(0.021, 0.022, 0.043), Kit.hexagon(0.048, 0.015, 0.032)], palm, FABRIC)
	Kit.box(self, Vector3(0.012, 0.053, 0.041), palm + Vector3(side * 0.016, 0, 0.008), LEATHER)
	add_child(index)
	index.position = Vector3(side * 0.034, 0.03, -0.021)
	for i in 4:
		var y := 0.03 - i * 0.02
		var base := Vector3(side * 0.034, y, -0.021)
		var joint := index if i == 0 else self
		var origin := Vector3.ZERO if i == 0 else base
		Kit.box(joint, Vector3(0.025, 0.017, 0.036), origin + Vector3(-side * 0.006, 0, -0.014),
			FABRIC, Vector3(0, side * 0.42, 0))
		Kit.box(joint, Vector3(0.042, 0.017, 0.019), origin + Vector3(-side * 0.032, 0, -0.026), LEATHER)
		Kit.box(joint, Vector3(0.014, 0.015, 0.02), origin + Vector3(side * 0.009, 0, 0), PAD,
			Vector3(0, side * 0.35, 0))
	# Polegar em oposição aos dedos.
	Kit.box(self, Vector3(0.058, 0.028, 0.03), Vector3(0, 0.016, 0.032), LEATHER,
		Vector3(0, 0, -side * 0.35))
	Kit.box(self, Vector3(0.025, 0.023, 0.06), Vector3(-side * 0.029, 0.031, 0.012), FABRIC,
		Vector3(0.28, side * 0.13, 0))
	add_child(_sleeve)
	Kit.cylinder(_sleeve, 0.043, 0.034, 0.056, Vector3(0, 0, 0.02), LEATHER, ALONG)
	Kit.cylinder(_sleeve, 0.045, 0.041, 0.029, Vector3(0, 0, 0.046), RUBBER, ALONG)
	Kit.cylinder(_sleeve, 0.046, 0.045, 0.007, Vector3(0, 0, 0.049), FABRIC, ALONG)
	Kit.cylinder(_sleeve, 0.059, 0.047, 0.044, Vector3(0, 0, 0.08), CLOTH.darkened(0.24), ALONG)
	Kit.cylinder(_sleeve, 0.066, 0.06, 0.095, Vector3(0, 0, 0.142), CLOTH, ALONG)
	Kit.cylinder(_sleeve, 0.067, 0.07, 0.036, Vector3(0, 0, 0.192), CLOTH.darkened(0.14), ALONG)
	Kit.cylinder(_sleeve, 0.093, 0.067, 0.57, Vector3(0, 0, 0.49), CLOTH, ALONG)


func point_sleeve(elbow: Vector3) -> void:
	# Cotovelo expresso no espaço da arma. A manga não gira com os dedos.
	var under := clampf(basis.z.y, 0, 1)
	_sleeve.position = Vector3(_side * 0.028, -0.015, 0.031).lerp(
		Vector3(_side * 0.036, -0.037, -0.025), under)
	var axis := transform.affine_inverse() * elbow - _sleeve.position
	_sleeve.basis = Basis(Quaternion(Vector3.BACK, axis.normalized()))
