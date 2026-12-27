class_name PlaneBody
extends Node3D
## Modelo de avião: caça ou bombardeiro. A origem fica no meio da fuselagem, com o nariz em -Z.

## Altura da origem quando apoiado nas rodas.
const STANCE := 1.9
const DARK := Color(0.14, 0.15, 0.16)
const GLASS := Color(0.12, 0.17, 0.21)

var gear := Node3D.new()
## Mísseis sob as asas; somem quando disparados.
var rails: Array[Node3D] = []
var trail_size := 1.0

var _paint: Color
var _stripe: Color
var _heavy: bool
var _flames: Array[Node3D] = []
var _trail: CPUParticles3D


func _init(paint: Color, stripe: Color, heavy := false) -> void:
	_paint = paint
	_stripe = stripe
	_heavy = heavy


func _ready() -> void:
	add_child(gear)
	if _heavy:
		_build_bomber()
	else:
		_build_fighter()
	_trail = Fx.puffs(Color(0.86, 0.88, 0.9), 44, 1.5)
	_trail.gravity = Vector3.ZERO
	_trail.initial_velocity_max = 0.6
	# Rastro mais grosso em quem é inimigo: ajuda a achar no céu.
	_trail.scale_amount_min = 0.35 * trail_size
	_trail.scale_amount_max = 0.8 * trail_size
	_trail.position.z = 8.0
	add_child(_trail)


## `power` de 0 a 1: chama das turbinas e rastro.
func burn(power: float) -> void:
	for f in _flames:
		f.visible = power > 0.02
		f.scale = Vector3(1.0, maxf(power, 0.05) * randf_range(0.85, 1.1), 1.0)
	_trail.emitting = power > 0.3


func _build_fighter() -> void:
	var under := _paint.darkened(0.14)
	Kit.loft(self, [Kit.hexagon(-7.6, 0.05, 0.05, -0.15), Kit.hexagon(-5.8, 0.46, 0.4, -0.05), Kit.hexagon(-3.4, 0.78, 0.68),
		Kit.hexagon(1.0, 1.0, 0.75), Kit.hexagon(5.0, 0.98, 0.62), Kit.hexagon(6.2, 0.75, 0.45)], Vector3.ZERO, _paint)
	Kit.loft(self, [Kit.hexagon(-1.9, 0.12, 0.05), Kit.hexagon(-0.9, 0.42, 0.42), Kit.hexagon(0.5, 0.45, 0.48), Kit.hexagon(2.2, 0.15, 0.05)],
		Vector3(0, 0.72, -2.7), GLASS)
	for s: float in [-1.0, 1.0]:
		# Entradas de ar
		Kit.box(self, Vector3(0.75, 0.85, 4.6), Vector3(s * 1.18, -0.12, 1.4), under)
		Kit.box(self, Vector3(0.6, 0.7, 0.06), Vector3(s * 1.18, -0.12, -0.92), DARK)
		_wing(s, [Vector2(0.9, -1.4), Vector2(5.2, 2.5), Vector2(5.2, 3.8), Vector2(0.9, 4.0)], 0.16, Vector3(0, 0.02, 0), _paint)
		_wing(s, [Vector2(4.2, 1.6), Vector2(5.22, 2.5), Vector2(5.22, 3.82), Vector2(4.2, 3.86)], 0.18, Vector3(0, 0.02, 0), _stripe)
		_wing(s, [Vector2(0.7, 4.6), Vector2(2.9, 6.2), Vector2(2.9, 6.9), Vector2(0.7, 6.7)], 0.12, Vector3(0, 0.05, 0), under)
		_fin([Vector2(0.0, 3.6), Vector2(2.0, 5.5), Vector2(2.0, 6.4), Vector2(0.0, 6.2)], Vector3(s * 0.85, 0.45, 0), s * 0.28, _paint)
		_fin([Vector2(1.45, 4.98), Vector2(2.02, 5.5), Vector2(2.02, 6.42), Vector2(1.45, 6.36)], Vector3(s * 0.85, 0.45, 0), s * 0.28, _stripe, 0.16)
		Kit.cylinder(self, 0.4, 0.46, 0.7, Vector3(s * 0.48, 0, 6.4), DARK, Vector3(PI / 2.0, 0, 0), 9)
		_flame(Vector3(s * 0.48, 0, 6.7), 0.32, 2.6)
		for x: float in [2.3, 3.6]:
			_rail(Vector3(s * x, -0.3, 1.9 + (x - 2.3) * 0.7), 0.11, 2.6)
	# Ordem de disparo: alterna os lados, de fora para dentro.
	rails = [rails[1], rails[3], rails[0], rails[2]]
	_wheel(Vector3(0, 0, -4.0), 0.28)
	for s: float in [-1.0, 1.0]:
		_wheel(Vector3(s * 1.3, 0, 1.9), 0.36)


func _build_bomber() -> void:
	var under := _paint.darkened(0.14)
	Kit.loft(self, [Kit.hexagon(-10.5, 0.3, 0.3, -0.2), Kit.hexagon(-9.0, 1.0, 0.95), Kit.hexagon(-6.0, 1.35, 1.35),
		Kit.hexagon(4.0, 1.35, 1.35), Kit.hexagon(11.0, 0.35, 0.45, 0.5)], Vector3.ZERO, _paint)
	Kit.loft(self, [Kit.hexagon(-1.0, 0.3, 0.05), Kit.hexagon(-0.3, 0.75, 0.42), Kit.hexagon(0.7, 0.75, 0.42), Kit.hexagon(1.5, 0.5, 0.05)],
		Vector3(0, 1.15, -7.6), GLASS)
	for s: float in [-1.0, 1.0]:
		_wing(s, [Vector2(1.1, -2.6), Vector2(11.0, 0.8), Vector2(11.0, 2.4), Vector2(1.1, 2.2)], 0.26, Vector3(0, 0.5, 0), _paint)
		_wing(s, [Vector2(9.4, 0.22), Vector2(11.03, 0.8), Vector2(11.03, 2.42), Vector2(9.4, 2.38)], 0.29, Vector3(0, 0.5, 0), _stripe)
		_wing(s, [Vector2(0.3, 8.8), Vector2(4.4, 10.0), Vector2(4.4, 11.0), Vector2(0.3, 11.0)], 0.16, Vector3(0, 0.75, 0), under)
		Kit.cylinder(self, 0.75, 0.62, 3.8, Vector3(s * 4.2, -0.25, -0.4), under, Vector3(PI / 2.0, PI, 0), 10)
		Kit.cylinder(self, 0.58, 0.58, 0.1, Vector3(s * 4.2, -0.25, -2.32), DARK, Vector3(PI / 2.0, 0, 0), 10)
		_flame(Vector3(s * 4.2, -0.25, 1.5), 0.36, 1.8)
		_rail(Vector3(s * 2.4, -0.35, 0.0), 0.24, 4.4)
	_fin([Vector2(0.0, 7.6), Vector2(3.6, 9.9), Vector2(3.6, 11.2), Vector2(0.0, 11.0)], Vector3(0, 0.7, 0), 0.0, _paint, 0.2)
	_fin([Vector2(2.7, 9.33), Vector2(3.63, 9.9), Vector2(3.63, 11.22), Vector2(2.7, 11.16)], Vector3(0, 0.7, 0), 0.0, _stripe, 0.24)


## Contorno da asa direita em (x, z); `side` -1 espelha para a esquerda.
func _wing(side: float, outline: Array[Vector2], thickness: float, pos: Vector3, color: Color) -> void:
	var points := PackedVector2Array()
	for p in outline:
		points.append(Vector2(p.x * side, p.y))
	Kit.slab(self, points, thickness, pos, color)


## Leme: o contorno usa (altura, z) e `lean` inclina para fora.
func _fin(outline: Array[Vector2], pos: Vector3, lean: float, color: Color, thickness := 0.12) -> void:
	Kit.slab(self, PackedVector2Array(outline), thickness, pos, color, Vector3(0, 0, PI / 2.0 - lean))


func _flame(pos: Vector3, radius: float, length: float) -> void:
	var pin := Node3D.new()
	pin.position = pos
	pin.rotation.x = PI / 2.0
	add_child(pin)
	for i in 2:
		var tint := Color(1.0, 0.6, 0.25) if i == 0 else Color(1.0, 0.88, 0.65)
		var size := 1.0 - i * 0.45
		var holder := Node3D.new()
		pin.add_child(holder)
		var f := Kit.cylinder(holder, 0.0, radius * size, length * size, Vector3(0, length * size / 2.0, 0), tint, Vector3.ZERO, 7)
		f.material_override = Kit.mat(tint, 4.0)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flames.append(holder)


func _rail(pos: Vector3, radius: float, length: float) -> void:
	Kit.box(self, Vector3(0.1, 0.25, length * 0.5), pos + Vector3(0, radius + 0.1, 0), DARK)
	var m := Node3D.new()
	m.position = pos
	add_child(m)
	Kit.cylinder(m, radius, radius, length, Vector3.ZERO, Color(0.85, 0.84, 0.8), Vector3(PI / 2.0, 0, 0), 7)
	Kit.cylinder(m, 0.0, radius, radius * 3.0, Vector3(0, 0, -length / 2.0 - radius * 1.5), Color(0.65, 0.12, 0.09), Vector3(-PI / 2.0, 0, 0), 7)
	for turn: float in [0.0, PI / 2.0]:
		Kit.box(m, Vector3(radius * 5.5, 0.03, length * 0.16), Vector3(0, 0, length * 0.42), DARK, Vector3(0, 0, turn + PI / 4.0))
	rails.append(m)


func _wheel(at: Vector3, radius: float) -> void:
	var y := -STANCE + radius
	Kit.box(gear, Vector3(0.14, absf(y) - 0.3, 0.14), Vector3(at.x, y / 2.0 - 0.15, at.z), Color(0.8, 0.8, 0.78))
	Kit.cylinder(gear, radius, radius, 0.24, Vector3(at.x, y, at.z), DARK, Vector3(0, 0, PI / 2.0), 10)
