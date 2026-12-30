class_name TrainingRing
extends Node3D
## Passagem do treino: portal no chão, argola no ar ou área para pairar. A próxima fica acesa.

enum Kind { GATE, RING, ZONE }
enum State { LATER, NEXT, DONE }

const LIT := Color("ffb13d")
const FAINT := Color("5d93b8")
## Quanto o helicóptero pode subir ou descer dentro da área de pairar.
const LIFT := 4.0
const GATE_TALL := 5.0

var kind: Kind
var radius: float

var _parts: Array[MeshInstance3D] = []
var _veil: MeshInstance3D


func _init(what := Kind.RING, wide := 7.0) -> void:
	kind = what
	radius = wide


func _ready() -> void:
	match kind:
		Kind.GATE:
			for side: float in [-1.0, 1.0]:
				_parts.append(Kit.box(self, Vector3(0.3, GATE_TALL, 0.3), Vector3(side * radius, GATE_TALL / 2.0, 0), LIT))
			_parts.append(Kit.box(self, Vector3(radius * 2.0 + 0.3, 0.35, 0.35), Vector3(0, GATE_TALL, 0), LIT))
		Kind.RING:
			_parts.append(Kit.mesh(self, _torus(radius), Vector3.ZERO, null, Vector3(PI / 2.0, 0, 0)))
		Kind.ZONE:
			for y: float in [-LIFT, LIFT]:
				_parts.append(Kit.mesh(self, _torus(radius), Vector3(0, y, 0), null))
			_veil = Kit.mesh(self, Kit.cylinder_mesh(radius, radius, LIFT * 2.0, 24), Vector3.ZERO, null)
			_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part in _parts:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark(State.LATER)


func _torus(wide: float) -> TorusMesh:
	var t := TorusMesh.new()
	var thick := maxf(0.28, wide * 0.045)
	t.inner_radius = wide
	t.outer_radius = wide + thick * 2.0
	t.rings = 20
	t.ring_segments = 6
	return t


func mark(state: State) -> void:
	visible = state != State.DONE
	var paint := Kit.mat(LIT, 2.2) if state == State.NEXT else Kit.mat(FAINT, 0.35)
	for part in _parts:
		part.material_override = paint
	if _veil:
		_veil.visible = state == State.NEXT
		if _veil.material_override == null:
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(LIT, 0.13)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			glass.cull_mode = BaseMaterial3D.CULL_DISABLED
			_veil.material_override = glass


## Se quem foi de `from` a `to` atravessou a passagem, de qualquer lado.
func passed(from: Vector3, to: Vector3) -> bool:
	var a := to_local(from)
	var b := to_local(to)
	if a.z * b.z > 0.0 or a.z == b.z:
		return false
	var at := a.lerp(b, a.z / (a.z - b.z))
	if kind == Kind.GATE:
		return absf(at.x) <= radius and absf(at.y) < GATE_TALL
	return Vector2(at.x, at.y).length() <= radius


## Se o ponto está dentro da área de pairar.
func inside(p: Vector3) -> bool:
	var at := to_local(p)
	return Vector2(at.x, at.z).length() <= radius and absf(at.y) <= LIFT
