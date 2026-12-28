class_name BaseInterior
extends Node3D
## Salas embaixo do convés: arsenal, operações, alojamento, hangar e campo de treinamento.
## Só o cenário e as posições; o que cada lugar faz fica em base_mission.gd.

const FLOOR := 6.0
## Lado de baixo do convés.
const ROOF := 15.4
const ROOM_H := 3.6
const RANGE_H := 6.0
const T := 0.3

const HANGAR := Rect2(-14.5, 34, 29, 66)
const ARSENAL := Rect2(-14.5, 8, 12.5, 13.5)
const OPS := Rect2(-14.5, 21.5, 12.5, 12.5)
const QUARTERS := Rect2(2, 21.5, 12.5, 12.5)
## Estantes de munição do arsenal, onde se compra equipamento.
const SHELVES := Vector3(-4.2, FLOOR, 8.6)
const RANGE := Rect2(-12, -64, 24, 72)
const BLOCK := Rect2(-14.5, 8, 29, 26)
## Linha de tiro: daqui para a proa ficam os alvos.
const FIRING_LINE := 4.0

const PAINT := Color("a9b3b5")
const TRIM := Color("4d6068")
const DECKING := Color("5b6366")
const STEEL := Color("3c4448")
const WOOD := Color("7b5a3c")
const INK := Color(0.96, 0.93, 0.85)
const AMBER := Color(0.95, 0.65, 0.2)
const SCREEN := Color("3fc6e8")

## Onde ficam as armas da parede, na ordem de Gun.PRIMARIES.
var gun_spots: Array[Vector3] = []
var bench := Vector3(-13.45, FLOOR + 1.32, 13.2)
var map_table := Vector3(-8.3, FLOOR, 27.9)
var cabinet := Vector3(7.0, FLOOR + 1.75, 21.68)
var range_console := Vector3(9.6, FLOOR, 5.4)
var hangar: Hangar
var training: TrainingRange

var _shell: StaticBody3D
var _medals: Array[Node3D] = []
var _pins: Array[MeshInstance3D] = []
var _stats: Label3D


func _ready() -> void:
	_shell = Kit.body(self, Vector3.ZERO)
	Sfx.room(_shell, AABB(Vector3(-14.5, FLOOR - 0.1, -64), Vector3(29, ROOF - FLOOR + 0.1, 164)))
	_build_shell()
	_build_stairs()
	_build_corridor()
	_build_arsenal()
	_build_ops()
	_build_quarters()
	_build_range()
	hangar = Hangar.new()
	add_child(hangar)
	refresh_records()


## Nome do lugar em que o jogador está, ou "" nos corredores.
static func place_at(p: Vector3) -> String:
	if p.y > ROOF:
		return "Convés"
	var at := Vector2(p.x, p.z)
	if HANGAR.has_point(at):
		return "Hangar"
	if ARSENAL.has_point(at):
		return "Arsenal"
	if OPS.has_point(at):
		return "Sala de operações"
	if QUARTERS.has_point(at):
		return "Alojamento"
	if RANGE.has_point(at):
		return "Campo de treinamento"
	return ""


# --- Peças -------------------------------------------------------------------

## Placa com texto; a frente aponta para +Z antes do giro.
static func sign_board(text: String, at: Vector3, yaw: float, tall := 0.4, color := INK) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = tall * 0.6 / 96.0
	l.outline_size = 0
	l.modulate = color
	l.position.z = 0.035
	var wide := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x * l.pixel_size + tall * 0.7
	Kit.box(n, Vector3(wide, tall, 0.05), Vector3.ZERO, Color("1b2327"))
	Kit.box(n, Vector3(wide, tall * 0.08, 0.06), Vector3(0, -tall * 0.5, 0), AMBER)
	n.add_child(l)
	return n


func _sign(text: String, at: Vector3, yaw: float, tall := 0.4, color := INK) -> void:
	add_child(sign_board(text, at, yaw, tall, color))


## Parede reta. `doors` tem um item por vão: centro, largura e altura.
func _wall(along_x: bool, at: float, from: float, to: float, h: float, doors: Array[Vector3] = [], color := PAINT) -> void:
	var cursor := from
	for d in doors:
		_wall_piece(along_x, at, cursor, d.x - d.y / 2.0, 0.0, h, color)
		_wall_piece(along_x, at, d.x - d.y / 2.0, d.x + d.y / 2.0, d.z, h, color)
		for side: float in [-1.0, 1.0]:
			var post := d.x + side * (d.y / 2.0 - 0.04)
			var p := Vector3(post, FLOOR + d.z / 2.0, at) if along_x else Vector3(at, FLOOR + d.z / 2.0, post)
			Kit.box(self, Vector3(0.08, d.z, T + 0.1) if along_x else Vector3(T + 0.1, d.z, 0.08), p, AMBER.darkened(0.25))
		var over := Vector3(d.x, FLOOR + d.z - 0.04, at) if along_x else Vector3(at, FLOOR + d.z - 0.04, d.x)
		Kit.box(self, Vector3(d.y, 0.08, T + 0.1) if along_x else Vector3(T + 0.1, 0.08, d.y), over, AMBER.darkened(0.25))
		cursor = d.x + d.y / 2.0
	_wall_piece(along_x, at, cursor, to, 0.0, h, color)


func _wall_piece(along_x: bool, at: float, from: float, to: float, low: float, high: float, color: Color) -> void:
	var length := to - from
	if length < 0.02 or high - low < 0.02:
		return
	var mid := (from + to) / 2.0
	var y := FLOOR + (low + high) / 2.0
	Kit.solid_box(_shell, Vector3(length, high - low, T) if along_x else Vector3(T, high - low, length),
		Vector3(mid, y, at) if along_x else Vector3(at, y, mid), color)
	# Barrado escuro, para dar a escala de uma pessoa.
	if low == 0.0:
		Kit.box(self, Vector3(length, 1.05, T + 0.03) if along_x else Vector3(T + 0.03, 1.05, length),
			Vector3(mid, FLOOR + 0.52, at) if along_x else Vector3(at, FLOOR + 0.52, mid), TRIM)


func _floor(area: Rect2, color: Color, lift := 0.01) -> void:
	Kit.box(self, Vector3(area.size.x, 0.02, area.size.y), Vector3(area.get_center().x, FLOOR + lift, area.get_center().y), color)


func _lamp(at: Vector3, reach := 9.0, power := 1.6, color := Color(1.0, 0.95, 0.84)) -> void:
	Kit.box(self, Vector3(1.5, 0.08, 0.36), at + Vector3(0, 0.03, 0), STEEL)
	var tube := Kit.box(self, Vector3(1.3, 0.05, 0.22), at - Vector3(0, 0.03, 0), color)
	tube.material_override = Kit.mat(color, 2.2)
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	World.Night.light(self, at - Vector3(0, 0.5, 0), color, reach, power)


func _screen(size: Vector2, at: Vector3, yaw: float, color := SCREEN, bars := 5) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	add_child(n)
	Kit.box(n, Vector3(size.x + 0.1, size.y + 0.1, 0.08), Vector3.ZERO, Color("15191b"))
	Kit.box(n, Vector3(size.x, size.y, 0.02), Vector3(0, 0, 0.045), color).material_override = Kit.mat(color.darkened(0.78), 0.6)
	var line := Kit.mat(color, 1.5)
	for i in bars:
		var w := size.x * (0.3 + 0.5 * fposmod(i * 0.37 + at.z * 0.13, 1.0))
		Kit.box(n, Vector3(w, size.y * 0.05, 0.01), Vector3(-size.x * 0.44 + w / 2.0, size.y * (0.36 - i * 0.72 / maxf(bars - 1, 1)), 0.06), color).material_override = line


func _crew(at: Vector3, yaw: float, vest: Color, pose: Crew.Pose) -> Crew:
	var c := Crew.new(vest, pose)
	c.position = at
	c.rotation.y = yaw
	add_child(c)
	return c


# --- Estrutura ---------------------------------------------------------------

func _build_shell() -> void:
	Kit.solid_box(_shell, Vector3(29.6, 0.4, 164.4), Vector3(0, FLOOR - 0.2, 18), DECKING)
	# Hangar
	for x: float in [HANGAR.position.x, HANGAR.end.x]:
		_wall(false, x, 34, 100, ROOF - FLOOR)
		_wall(false, x, 8, 34, ROOM_H)
	_wall(true, 100, -14.5, 14.5, ROOF - FLOOR)
	_wall(true, 34, -14.5, 14.5, ROOF - FLOOR, [Vector3(0, 3.2, 2.9)])
	# Corredor e salas
	_wall(false, -2, 8, 34, ROOM_H, [Vector3(17, 1.9, 2.4), Vector3(27.9, 1.9, 2.4)])
	_wall(false, 2, 8, 34, ROOM_H, [Vector3(12.5, 1.9, 2.4), Vector3(27.9, 1.9, 2.4)])
	_wall(true, 21.5, -14.5, -2, ROOM_H)
	_wall(true, 21.5, 2, 14.5, ROOM_H)
	_wall(true, 8, -14.5, 14.5, RANGE_H, [Vector3(-8, 1.9, 2.4), Vector3(0, 2.4, 2.6)])
	# Campo de treinamento
	for x: float in [RANGE.position.x, RANGE.end.x]:
		_wall(false, x, -64, 8, RANGE_H, [], Color("8f9692"))
	_wall(true, -64, -12, 12, RANGE_H, [], Color("6f6a5e"))
	for r in BaseCarrier.pieces(BLOCK, [BaseCarrier.HATCH]):
		Kit.solid_box(_shell, Vector3(r.size.x, 0.2, r.size.y), Vector3(r.get_center().x, FLOOR + ROOM_H + 0.1, r.get_center().y), PAINT.darkened(0.12))
	Kit.solid_box(_shell, Vector3(24.4, 0.2, 72.4), Vector3(0, FLOOR + RANGE_H + 0.1, -28), Color("7d8483"))


## Dois lances: do convés ao patamar e do patamar ao corredor.
func _build_stairs() -> void:
	var hole := BaseCarrier.HATCH
	const RUN := 8.0
	const STEPS := 20
	var mid := (Carrier.DECK + FLOOR) / 2.0
	var z0 := hole.position.y
	var rise := (Carrier.DECK - FLOOR) / 2.0
	_wall(false, hole.position.x, z0, hole.end.y, ROOF - FLOOR)
	_wall(false, hole.end.x, z0, hole.end.y, ROOF - FLOOR)
	_wall(true, hole.end.y, hole.position.x, hole.end.x, ROOF - FLOOR)
	_wall(true, z0, hole.position.x, hole.end.x, ROOF - FLOOR, [Vector3(9.2, 2.1, 3.0)])
	Kit.solid_box(_shell, Vector3(4.6, 0.3, hole.end.y - z0 - RUN), Vector3(10.3, mid - 0.15, (z0 + RUN + hole.end.y) / 2.0), DECKING)
	# Lance de cima (x maior) desce para a popa; o de baixo volta para a proa.
	for flight: Array in [[11.45, 2.3, Carrier.DECK, mid], [9.15, 2.3, FLOOR, mid]]:
		var x: float = flight[0]
		var w: float = flight[1]
		var near: float = flight[2]
		var far: float = flight[3]
		for i in STEPS:
			var y := lerpf(near, far, (i + 0.5) / STEPS)
			var under := maxf(y - FLOOR, 0.05)
			Kit.box(self, Vector3(w, under, RUN / STEPS), Vector3(x, FLOOR + under / 2.0, z0 + (i + 0.5) * RUN / STEPS), DECKING.lightened(0.1 if i % 2 == 0 else 0.02))
		# A rampa invisível fica rente aos degraus, para subir sem tropeçar.
		var ramp := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for s: float in [-w / 2.0, w / 2.0]:
			points.append_array([Vector3(x + s, FLOOR - 0.1, z0), Vector3(x + s, near, z0),
				Vector3(x + s, far, z0 + RUN), Vector3(x + s, FLOOR - 0.1, z0 + RUN)])
		ramp.points = points
		Kit.collider(_shell, ramp, Vector3.ZERO)
	var slope := atan(rise / RUN)
	var length := Vector2(RUN, rise).length()
	Kit.solid_box(_shell, Vector3(0.08, 0.95, length), Vector3(10.3, (Carrier.DECK + mid) / 2.0 + 0.55, z0 + RUN / 2.0), TRIM, Vector3(slope, 0, 0))
	for y: float in [FLOOR + 3.2, ROOF - 1.2]:
		World.Night.light(self, Vector3(10.3, y, z0 + 8.6), Color(1.0, 0.92, 0.8), 9.0, 1.7)


func _build_corridor() -> void:
	_floor(Rect2(-1.85, 8, 3.7, 26), Color("6f7a7c"))
	for x: float in [-1.5, 1.5]:
		_floor(Rect2(x - 0.05, 8, 0.1, 26), AMBER, 0.02)
	for z: float in [11.5, 18.0, 24.5, 31.0]:
		_lamp(Vector3(0, FLOOR + 3.5, z), 7.0, 1.2)
	for i in 3:
		Kit.cylinder(self, 0.06, 0.06, 25.6, Vector3(-1.6 + i * 0.17, FLOOR + 3.35, 21), [Color("a4483a"), Color("8c979b"), Color("3f6f8d")][i], Vector3(PI / 2.0, 0, 0))
	_sign("ARSENAL", Vector3(-1.8, FLOOR + 2.72, 17), PI / 2.0, 0.42)
	_sign("SALA DE OPERAÇÕES", Vector3(-1.8, FLOOR + 2.72, 27.9), PI / 2.0, 0.36)
	_sign("CONVÉS  ▲", Vector3(1.8, FLOOR + 2.72, 12.5), -PI / 2.0, 0.42)
	_sign("ALOJAMENTO", Vector3(1.8, FLOOR + 2.72, 27.9), -PI / 2.0, 0.42)
	_sign("CAMPO DE TREINAMENTO", Vector3(0, FLOOR + 2.95, 8.2), 0.0, 0.36)
	_sign("HANGAR", Vector3(0, FLOOR + 3.18, 33.8), PI, 0.36)
	# Saguão da escada
	_lamp(Vector3(5, FLOOR + 3.5, 12), 8.0, 1.4)
	_sign("▲  CONVÉS", Vector3(9.2, FLOOR + 3.25, 10.2), PI, 0.36)
	_sign("CORREDOR  ▶", Vector3(4.9, FLOOR + 2.0, 21.32), PI, 0.36)
	for i in 3:
		Kit.solid_box(_shell, Vector3(0.8, 0.9, 0.8), Vector3(3.0 + i * 0.95, FLOOR + 0.45, 20.7), WOOD.lightened(0.08 * i))
	_crew(Vector3(3.0, FLOOR, 9.0), -PI / 2.0, Crew.KHAKI, Crew.Pose.GUARD)


# --- Arsenal -----------------------------------------------------------------

func _build_arsenal() -> void:
	_floor(ARSENAL.grow(-0.15), Color("59614f"))
	for x: float in [-11.3, -5.2]:
		for z: float in [11.6, 17.6]:
			_lamp(Vector3(x, FLOOR + 3.5, z), 8.0, 1.5)
	# Painel das armas, na parede do fundo
	Kit.box(self, Vector3(12.0, 1.9, 0.08), Vector3(-8.25, FLOOR + 1.75, 21.3), Color("2d3330"))
	for i in Gun.PRIMARIES.size():
		var at := Vector3(-3.4 - i * 2.42, FLOOR + 1.75, 21.05)
		gun_spots.append(at)
		for side: float in [-0.45, 0.45]:
			Kit.box(self, Vector3(0.05, 0.06, 0.26), at + Vector3(side, -0.12, 0.1), STEEL)
		_sign(Gun.PRIMARIES[i].title.to_upper(), at + Vector3(0, -0.68, 0.18), PI, 0.24)
	# Bancada, contra o casco
	Kit.solid_box(_shell, Vector3(1.5, 0.12, 5.2), Vector3(-13.55, FLOOR + 0.94, 13.2), WOOD)
	for z: float in [10.9, 15.5]:
		Kit.solid_box(_shell, Vector3(1.3, 0.88, 0.2), Vector3(-13.55, FLOOR + 0.44, z), STEEL)
	Kit.box(self, Vector3(0.7, 0.03, 1.7), Vector3(-13.45, FLOOR + 1.015, 13.2), Color("2c4a3d"))
	Kit.box(self, Vector3(0.06, 1.3, 4.6), Vector3(-14.3, FLOOR + 1.95, 13.2), Color("39423f"))
	for i in 9:
		var tall := 0.2 + 0.1 * (i % 3)
		Kit.box(self, Vector3(0.05, tall, 0.05), Vector3(-14.24, FLOOR + 2.2, 11.4 + i * 0.45), [Color("b9bfc2"), Color("c4562f"), Color("d2a53c")][i % 3])
	Kit.box(self, Vector3(0.36, 0.28, 0.5), Vector3(-13.6, FLOOR + 1.14, 15.1), Color("b33a2c"))
	Kit.box(self, Vector3(0.3, 0.2, 0.4), Vector3(-13.6, FLOOR + 1.1, 11.2), Color("4a5a3a"))
	World.Night.light(self, Vector3(-12.9, FLOOR + 2.4, 13.2), Color(1.0, 0.9, 0.72), 3.6, 1.6)
	_sign("BANCADA", Vector3(-14.25, FLOOR + 2.9, 13.2), PI / 2.0, 0.34)
	# Estantes de munição ao lado da saída para o treino
	for shelf in 3:
		Kit.solid_box(_shell, Vector3(3.4, 0.06, 0.7), Vector3(-4.2, FLOOR + 0.35 + shelf * 0.75, 8.6), STEEL)
		for i in 5:
			Kit.box(self, Vector3(0.52, 0.34, 0.5), Vector3(-5.5 + i * 0.65, FLOOR + 0.55 + shelf * 0.75, 8.6), Color("4a5a3a") if (i + shelf) % 3 != 0 else Color("7b5a3c"))
	for x: float in [-5.9, -2.5]:
		Kit.box(self, Vector3(0.06, 2.3, 0.7), Vector3(x, FLOOR + 1.15, 8.6), STEEL)
	_sign("CAMPO DE TREINAMENTO", Vector3(-8, FLOOR + 2.75, 8.2), 0.0, 0.32)
	_sign("EQUIPAMENTOS", Vector3(SHELVES.x, FLOOR + 2.75, 8.2), 0.0, 0.32)
	_crew(Vector3(-12.2, FLOOR, 16.6), PI / 2.0, Crew.KHAKI, Crew.Pose.STAND)


# --- Sala de operações -------------------------------------------------------

func _build_ops() -> void:
	_floor(OPS.grow(-0.15), Color("34414a"))
	for x: float in [-11.6, -4.9]:
		_lamp(Vector3(x, FLOOR + 3.5, 27.9), 8.5, 1.1, Color(0.75, 0.88, 1.0))
	# Mesa com o mapa em relevo
	var top := map_table + Vector3(0, 0.96, 0)
	Kit.solid_box(_shell, Vector3(5.5, 0.14, 3.5), top - Vector3(0, 0.07, 0), STEEL)
	Kit.solid_box(_shell, Vector3(4.2, 0.84, 2.2), map_table + Vector3(0, 0.42, 0), TRIM)
	Kit.box(self, Vector3(5.1, 0.02, 3.1), top + Vector3(0, 0.01, 0), Color("1d5470")).material_override = Kit.mat(Color("1d5470"), 0.35)
	for land in OpsMap.LANDS:
		var outline := PackedVector2Array()
		for p: Vector2 in land.outline:
			outline.append(_on_table(p))
		Kit.slab(self, outline, 0.05, top + Vector3(0, 0.04, 0), land.color)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for spot: Array in [[Vector2(80, 13), 0.28, 0.3], [Vector2(88, 17), 0.24, 0.22], [Vector2(75, 20), 0.18, 0.15], [Vector2(12, 40), 0.16, 0.08], [Vector2(27, 48), 0.14, 0.07]]:
		var at := _on_table(spot[0])
		Kit.mountain(self, top + Vector3(at.x, 0.06, at.y), spot[1], spot[2], Color("9aa0a5") if spot[0].x > 50 else Color("b98c50"), rng)
	for i in 26:
		var at := _on_table(Vector2(rng.randf_range(69, 91), rng.randf_range(38, 51)))
		Kit.cylinder(self, 0.0, 0.05, 0.1, top + Vector3(at.x, 0.11, at.y), Color("2f6338"), Vector3.ZERO, 5)
	for i in 12:
		var at := _on_table(Vector2(8 + (i % 4) * 3.4, 8 + (i / 4) * 4.0))
		Kit.box(self, Vector3(0.08, 0.06 + 0.05 * (i * 5 % 4), 0.08), top + Vector3(at.x, 0.11, at.y), Color("cfc8ba"))
	var ship := _on_table(OpsMap.CARRIER)
	Kit.box(self, Vector3(0.1, 0.05, 0.42), top + Vector3(ship.x, 0.05, ship.y), Color("8d989f"))
	Kit.box(self, Vector3(0.04, 0.07, 0.08), top + Vector3(ship.x + 0.05, 0.1, ship.y), Color("aab4b9"))
	for i in MissionList.ALL.size():
		var at := _on_table(OpsMap.place(i))
		var foot := top + Vector3(at.x, 0.06, at.y)
		Kit.cylinder(self, 0.008, 0.008, 0.36, foot + Vector3(0, 0.18, 0), INK, Vector3.ZERO, 5)
		_pins.append(Kit.box(self, Vector3.ONE * 0.1, foot + Vector3(0, 0.4, 0), AMBER, Vector3(PI / 4.0, 0, PI / 4.0)))
	# Telões e consoles na parede do casco
	_screen(Vector2(3.4, 1.7), Vector3(-14.25, FLOOR + 2.15, 27.9), PI / 2.0, Color("4fd6a0"), 7)
	for s: float in [-1.0, 1.0]:
		_screen(Vector2(1.9, 1.2), Vector3(-14.25, FLOOR + 2.15, 27.9 + s * 3.2), PI / 2.0)
		Kit.solid_box(_shell, Vector3(0.9, 0.8, 2.6), Vector3(-13.6, FLOOR + 0.4, 27.9 + s * 2.6), STEEL)
		Kit.box(self, Vector3(0.7, 0.05, 2.5), Vector3(-13.5, FLOOR + 0.84, 27.9 + s * 2.6), Color("20282c"), Vector3(0, 0, -0.15))
		for i in 6:
			var key := [Color("e8a13a"), SCREEN, Color("57d98b")][i % 3] as Color
			Kit.box(self, Vector3(0.12, 0.03, 0.18), Vector3(-13.45, FLOOR + 0.88, 27.9 + s * 2.6 - 1.0 + i * 0.4), key).material_override = Kit.mat(key, 1.2)
		_crew(Vector3(-12.75, FLOOR, 27.9 + s * 2.6), PI / 2.0, Crew.BLUE, Crew.Pose.TYPE)
	_screen(Vector2(2.6, 1.3), Vector3(-8.3, FLOOR + 2.3, 33.75), PI, Color("e8a13a"), 6)
	_sign("SALA DE OPERAÇÕES", Vector3(-8.3, FLOOR + 3.25, 33.8), PI, 0.32)
	_crew(Vector3(-6.4, FLOOR, 30.3), 0.35, Crew.WHITE, Crew.Pose.STAND)


## Ponto do mapa (100 x 60) em metros, a partir do centro da mesa.
func _on_table(p: Vector2) -> Vector2:
	return (p - Vector2(50, 30)) * 0.05


# --- Alojamento --------------------------------------------------------------

func _build_quarters() -> void:
	_floor(QUARTERS.grow(-0.15), Color("6b5a4b"))
	for x: float in [5.2, 11.0]:
		_lamp(Vector3(x, FLOOR + 3.5, 27.9), 9.0, 1.5, Color(1.0, 0.87, 0.68))
	# Beliches
	for i in 3:
		var z := 24.0 + i * 3.6
		for y: float in [0.45, 1.55]:
			Kit.solid_box(_shell, Vector3(2.1, 0.12, 1.0), Vector3(13.2, FLOOR + y, z), STEEL)
			Kit.box(self, Vector3(2.0, 0.14, 0.92), Vector3(13.2, FLOOR + y + 0.12, z), Color("d8d2c2"))
			Kit.box(self, Vector3(1.35, 0.06, 0.96), Vector3(12.9, FLOOR + y + 0.2, z), [Color("4d5f3f"), Color("35506b"), Color("7a3b30")][i])
			Kit.box(self, Vector3(0.4, 0.1, 0.6), Vector3(13.95, FLOOR + y + 0.24, z), INK)
		for x: float in [12.2, 14.2]:
			for s: float in [-0.48, 0.48]:
				Kit.box(self, Vector3(0.07, 2.1, 0.07), Vector3(x, FLOOR + 1.05, z + s), STEEL)
	# Armários
	for i in 6:
		Kit.solid_box(_shell, Vector3(0.72, 2.1, 0.6), Vector3(9.6 + i * 0.76, FLOOR + 1.05, 33.5), Color("5d7480").darkened(0.06 * (i % 2)))
		Kit.box(self, Vector3(0.05, 0.16, 0.04), Vector3(9.85 + i * 0.76, FLOOR + 1.1, 33.18), INK)
	# Mesa de cartas
	Kit.solid_box(_shell, Vector3(1.5, 0.08, 1.5), Vector3(6.4, FLOOR + 0.78, 28.4), WOOD)
	Kit.cylinder(self, 0.1, 0.35, 0.76, Vector3(6.4, FLOOR + 0.38, 28.4), STEEL)
	for a in 4:
		var side := Vector3(cos(a * PI / 2.0), 0, sin(a * PI / 2.0))
		Kit.cylinder(self, 0.22, 0.22, 0.45, Vector3(6.4, FLOOR + 0.22, 28.4) + side * 1.15, Color("7a3b30"))
	for i in 5:
		Kit.box(self, Vector3(0.1, 0.01, 0.15), Vector3(6.0 + i * 0.18, FLOOR + 0.83, 28.2 + (i % 2) * 0.35), INK, Vector3(0, i * 0.7, 0))
	# Medalheiro
	Kit.box(self, Vector3(6.6, 1.95, 0.1), cabinet + Vector3(0, 0, 0.02), WOOD.darkened(0.25))
	Kit.box(self, Vector3(6.3, 1.65, 0.04), cabinet + Vector3(0, 0, 0.07), Color("243240"))
	_sign("MEDALHAS", cabinet + Vector3(0, 1.2, 0.05), 0.0, 0.32)
	for i in Progress.MEDALS.size():
		var medal := Node3D.new()
		medal.position = cabinet + Vector3(-2.6 + (i % 6) * 1.04, 0.5 - (i / 6) * 0.54, 0.12)
		medal.scale = Vector3.ONE * 0.85
		add_child(medal)
		_medals.append(medal)
	World.Night.light(self, cabinet + Vector3(0, 0.6, 1.6), Color(1.0, 0.9, 0.7), 4.5, 1.2)
	# Mural com os números
	Kit.box(self, Vector3(4.6, 2.2, 0.08), Vector3(5.6, FLOOR + 1.85, 33.8), WOOD.darkened(0.1))
	Kit.box(self, Vector3(4.4, 2.0, 0.04), Vector3(5.6, FLOOR + 1.85, 33.74), Color("22332c"))
	_stats = Label3D.new()
	_stats.font_size = 64
	_stats.pixel_size = 0.0028
	_stats.outline_size = 0
	_stats.modulate = INK
	_stats.position = Vector3(5.6, FLOOR + 1.85, 33.7)
	_stats.rotation.y = PI
	add_child(_stats)
	_crew(Vector3(10.4, FLOOR, 26.0), PI / 2.0, Crew.GREEN, Crew.Pose.STAND)


## Acende as medalhas conquistadas, os marcos do mapa e os números do mural.
func refresh_records() -> void:
	for i in _medals.size():
		for child in _medals[i].get_children():
			child.queue_free()
		var data := Progress.MEDALS[i]
		var won := Progress.has_medal(data)
		var blank := Color("33424f")
		Kit.box(_medals[i], Vector3(0.2, 0.24, 0.02), Vector3(0, 0.16, 0), data.ribbon if won else blank)
		Kit.box(_medals[i], Vector3(0.05, 0.24, 0.025), Vector3(0, 0.16, 0), INK if won else blank.lightened(0.08))
		var gold := Color("e6b84a") if won else blank.darkened(0.15)
		Kit.cylinder(_medals[i], 0.13, 0.13, 0.03, Vector3(0, -0.06, 0.01), gold, Vector3(PI / 2.0, 0, 0), 10)
		Kit.cylinder(_medals[i], 0.07, 0.07, 0.04, Vector3(0, -0.06, 0.012), gold.lightened(0.25), Vector3(PI / 2.0, 0, 0), 5)
	for i in _pins.size():
		var done := Progress.cleared(i)
		var color := Color("57d98b") if done else AMBER
		_pins[i].material_override = Kit.mat(color, 2.0)
	var s := Progress.stats
	_stats.text = "REGISTRO DE SERVIÇO\n%s\nMissões cumpridas   %d\nInimigos abatidos   %d\nVeículos destruídos   %d\nPrecisão   %d%%\nMedalhas   %d de %d" % [
		Progress.rank_title(), s.won, s.kills, s.wrecks, roundi(Progress.accuracy() * 100.0), Progress.medals_won(), Progress.MEDALS.size()]


# --- Campo de treinamento ----------------------------------------------------

func _build_range() -> void:
	_floor(Rect2(-11.85, FIRING_LINE, 23.7, 4), Color("6f7a7c"))
	_floor(Rect2(-11.85, -63.85, 23.7, 63.85 + FIRING_LINE), Color("8b7c63"))
	# Balcão com cinco posições
	Kit.solid_box(_shell, Vector3(23.7, 0.1, 0.7), Vector3(0, FLOOR + 1.05, FIRING_LINE), WOOD)
	Kit.solid_box(_shell, Vector3(23.7, 1.0, 0.3), Vector3(0, FLOOR + 0.5, FIRING_LINE - 0.1), TRIM)
	for i in 6:
		Kit.solid_box(_shell, Vector3(0.12, 1.3, 1.3), Vector3(-11.8 + i * 4.72, FLOOR + 1.7, FIRING_LINE - 0.1), STEEL)
	for i in 5:
		_sign(str(i + 1), Vector3(-9.44 + i * 4.72, FLOOR + 0.6, FIRING_LINE + 0.1), 0.0, 0.5)
	training = TrainingRange.new()
	training.position = Vector3(0, FLOOR, FIRING_LINE)
	add_child(training)
	for data in TrainingRange.TARGETS:
		if data.reach > 0.0:
			for s: float in [-0.12, 0.12]:
				Kit.box(self, Vector3(data.reach * 2.0 + 1.2, 0.05, 0.05), Vector3(data.x, FLOOR + 0.035, FIRING_LINE - data.dist + s), STEEL)
	for dist: int in [10, 20, 35, 55]:
		_floor(Rect2(-11.85, FIRING_LINE - dist + 0.8, 23.7, 0.1), INK, 0.015)
		for s: float in [-1.0, 1.0]:
			_sign("%d m" % dist, Vector3(s * 11.78, FLOOR + 1.9, FIRING_LINE - dist), -s * PI / 2.0, 0.7)
	for z: float in [4.5, -9.0, -22.0, -35.0, -48.0, -60.0]:
		for x: float in [-6.0, 6.0]:
			_lamp(Vector3(x, FLOOR + 5.9, z), 14.0, 2.0)
	# Barreira de areia e sacos no fundo
	for i in 9:
		Kit.box(self, Vector3(3.2, 2.4 + (i % 3) * 0.3, 2.6), Vector3(-11 + i * 2.75, FLOOR + 0.7, -62.6), Color("8b7355").darkened(0.05 * (i % 2)), Vector3(0.45, 0, 0))
	# Painel do desafio
	Kit.solid_box(_shell, Vector3(0.7, 1.05, 0.5), range_console + Vector3(0, 0.52, 0), STEEL)
	Kit.box(self, Vector3(0.62, 0.04, 0.46), range_console + Vector3(0, 1.08, 0), Color("15191b"), Vector3(0.3, 0, 0))
	var button := Kit.cylinder(self, 0.11, 0.13, 0.08, range_console + Vector3(0, 1.13, 0.02), Color.RED, Vector3(0.3, 0, 0), 12)
	button.material_override = Kit.mat(Color(1.0, 0.2, 0.12), 1.6)
	_sign("DESAFIO", range_console + Vector3(2.2, 1.9, -0.6), -PI / 2.0, 0.36)
	_crew(Vector3(-10.6, FLOOR, 6.9), -PI / 2.0, Crew.RED, Crew.Pose.WATCH).rotation.y = 0.0
