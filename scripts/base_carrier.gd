class_name BaseCarrier
extends Carrier
## Porta-aviões da base: o mesmo navio, com o convés aberto para a escada e para o elevador.
## O que há embaixo fica em base_interior.gd, e quem trabalha em cima, em deck_traffic.gd.

## Aberturas no convés, em (x, z).
const HATCH := Rect2(8.0, 10.4, 4.6, 10.4)
const LIFT := Rect2(2.5, 83.0, 11.0, 14.0)
## Porta da casinha da escada, na altura do convés.
const DOOR := Vector3(11.4, DECK, 8.6)
const HELIPAD := Vector3(11.0, DECK, -58.0)


func _ready() -> void:
	super()
	# Um tiro perdido no treino de veículos não afunda a base.
	safe = true


func _physics_process(delta: float) -> void:
	# Sem inimigos por perto: só o radar trabalha.
	_dish.rotation.y = fposmod(_dish.rotation.y + delta * 1.3, TAU)


## Divide um retângulo em pedaços que contornam os buracos, em faixas ao longo de z.
static func pieces(area: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var cuts: Array[float] = [area.position.y, area.end.y]
	for h in holes:
		cuts.append_array([h.position.y, h.end.y])
	cuts.sort()
	var out: Array[Rect2] = []
	for i in cuts.size() - 1:
		if cuts[i + 1] - cuts[i] < 0.01:
			continue
		var mid := (cuts[i] + cuts[i + 1]) / 2.0
		var across := holes.filter(func(h: Rect2) -> bool: return h.position.y < mid and h.end.y > mid)
		across.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
		var x := area.position.x
		for h: Rect2 in across:
			out.append(Rect2(x, cuts[i], h.position.x - x, cuts[i + 1] - cuts[i]))
			x = h.end.x
		out.append(Rect2(x, cuts[i], area.end.x - x, cuts[i + 1] - cuts[i]))
	return out


func _build_main_deck(top: float) -> void:
	var edge := HATCH.position.y
	Kit.slab(model, PackedVector2Array([Vector2(-12, -130), Vector2(12, -130), Vector2(20, -105), Vector2(20, edge), Vector2(-20, edge), Vector2(-20, -105)]), 1.6, Vector3(0, top, 0), TAR)
	_block_plate(Rect2(-20, -105, 40, 105 + edge))
	for p in pieces(Rect2(-20, edge, 40, 122 - edge), [HATCH, LIFT]):
		Kit.box(model, Vector3(p.size.x, 1.6, p.size.y), Vector3(p.get_center().x, top, p.get_center().y), TAR)
		_block_plate(p)
	_build_hatch_house()
	_build_pad()


## Casinha sobre a escada, com a porta virada para a proa.
func _build_hatch_house() -> void:
	const H := 2.8
	const T := 0.2
	var area := HATCH.grow_individual(T, 1.6, T, T)
	var mid := area.get_center()
	for x: float in [area.position.x + T / 2.0, area.end.x - T / 2.0]:
		_solid(Vector3(T, H, area.size.y), Vector3(x, DECK + H / 2.0, mid.y), HULL)
	_solid(Vector3(area.size.x, H, T), Vector3(mid.x, DECK + H / 2.0, area.end.y - T / 2.0), HULL)
	# Frente, com a porta
	var front := area.position.y + T / 2.0
	var left := DOOR.x - 0.9 - area.position.x
	_solid(Vector3(left, H, T), Vector3(area.position.x + left / 2.0, DECK + H / 2.0, front), HULL)
	var right := area.end.x - DOOR.x - 0.9
	_solid(Vector3(right, H, T), Vector3(area.end.x - right / 2.0, DECK + H / 2.0, front), HULL)
	_solid(Vector3(1.8, H - 2.2, T), Vector3(DOOR.x, DECK + (H + 2.2) / 2.0, front), HULL)
	_solid(Vector3(area.size.x + 0.3, 0.16, area.size.y + 0.3), Vector3(mid.x, DECK + H + 0.08, mid.y), HULL.darkened(0.15))
	for x: float in [-0.95, 0.95]:
		Kit.box(model, Vector3(0.1, 2.3, 0.3), Vector3(DOOR.x + x, DECK + 1.15, front), YELLOW)
	Kit.box(model, Vector3(2.0, 0.1, 0.3), Vector3(DOOR.x, DECK + 2.25, front), YELLOW)
	var lamp := Kit.box(model, Vector3(0.5, 0.12, 0.2), Vector3(DOOR.x, DECK + 2.6, front - 0.2), WHITE)
	lamp.material_override = Kit.mat(Color(1.0, 0.85, 0.55), 2.5)
	# Guarda-corpo entre o patamar e o lance de baixo
	_solid(Vector3(DOOR.x - 1.1 - HATCH.position.x, 1.0, 0.1), Vector3((HATCH.position.x + DOOR.x - 1.1) / 2.0, DECK + 0.5, HATCH.position.y - 0.05), YELLOW)
	var board := BaseInterior.sign_board("BASE  ▼", Vector3(mid.x - 1.35, DECK + 1.7, front - 0.13), PI, 0.34, Color(0.96, 0.93, 0.85))
	model.add_child(board)
	var side := BaseInterior.sign_board("▼  ARSENAL · OPERAÇÕES · HANGAR", Vector3(area.position.x - 0.03, DECK + 1.8, mid.y), -PI / 2.0, 0.42, Color(0.96, 0.93, 0.85))
	model.add_child(side)


func _build_pad() -> void:
	var c := HELIPAD
	for i in 24:
		var a := TAU * i / 24.0
		var dash := Kit.box(model, Vector3(1.25, 0.04, 0.28), c + Vector3(cos(a) * 5.6, 0.02, sin(a) * 5.6), WHITE, Vector3(0, -a + PI / 2.0, 0))
		dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint_line(Vector2(0.5, 4.0), c.x - 1.3, c.z)
	_paint_line(Vector2(0.5, 4.0), c.x + 1.3, c.z)
	_paint_line(Vector2(2.2, 0.5), c.x, c.z)
	# Contorno do elevador
	for x: float in [LIFT.position.x - 0.2, LIFT.end.x + 0.2]:
		_paint_line(Vector2(0.2, LIFT.size.y + 0.6), x, LIFT.get_center().y, YELLOW)
	for z: float in [LIFT.position.y - 0.2, LIFT.end.y + 0.2]:
		_paint_line(Vector2(LIFT.size.x + 0.6, 0.2), LIFT.get_center().x, z, YELLOW)


## Aviões estacionados; o que se move no convés fica em deck_traffic.gd.
func _build_parked() -> void:
	for spot: Array in [[Vector3(12.5, DECK, 44), 0.75], [Vector3(12.5, DECK, 62), 0.75], [Vector3(7, DECK, -20), 0.0]]:
		var p := PlaneBody.new(Color(0.42, 0.47, 0.52), Color(0.3, 0.45, 0.6))
		p.position = spot[0] + Vector3(0, PlaneBody.STANCE, 0)
		p.rotation.y = spot[1]
		model.add_child(p)
		p.burn(0.0)
		var hull := BoxShape3D.new()
		hull.size = Vector3(3.0, 3.5, 13)
		Kit.collider(self, hull, p.position, p.rotation)
		var wings := BoxShape3D.new()
		wings.size = Vector3(10.4, 1.4, 4.4)
		Kit.collider(self, wings, p.position + Basis(Vector3.UP, spot[1]) * Vector3(0, 0, 1.6), p.rotation)


func _solid(size: Vector3, at: Vector3, color: Color) -> void:
	Kit.box(model, size, at, color)
	_block(size, at)
