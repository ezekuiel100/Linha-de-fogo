class_name TrainingField
extends Node3D
## Campo de instrução: a pista dos tanques, os helipontos e os obstáculos do helicóptero, numa ilha
## ligada à base por um aterro. As coordenadas locais partem do chão do centro; -Z é o norte.

signal cone_down

const ORIGIN := Vector3(344, 4, 0)
const HALF := Vector2(130, 115)
## Aterro que vem da ilha da base: posição em z, meia largura e onde ele começa, em x.
const GATE_Z := 26.0
const ROAD := 5.0
const SHORE := -160.0

const BOOTH := Vector3(-112, 0, 12)
const TANK_STAND := Vector3(-100, 0, -8)
const PAD_A := Vector3(-100, 0, 50)
const PAD_B := Vector3(92, 0, 90)
## Fim da pista e posto de tiro do tanque.
const FIRING := Vector3(-56, 0, -26)
## Passagens da pista, em (x, z).
const GATES: Array[Vector2] = [
	Vector2(-96, -34), Vector2(-104.5, -56), Vector2(-96, -78), Vector2(-82, -100), Vector2(-36, -100),
	Vector2(-2, -100), Vector2(46, -100), Vector2(92, -98), Vector2(106, -80), Vector2(92, -60),
	Vector2(60, -52), Vector2(36, -64), Vector2(-32, -58), Vector2(-54, -36)]
const GATE_HALF := 5.0
## Argolas do helicóptero, na ordem.
const RINGS: Array[Vector3] = [
	Vector3(56, 12, 66), Vector3(84, 17, 42), Vector3(104, 22, 12), Vector3(84, 14, -12), Vector3(48, 9, 10),
	Vector3(20, 19, 28), Vector3(-14, 28, 4), Vector3(-46, 15, 20), Vector3(-74, 8, 48)]
const RING_RADIUS := 7.0
const ZONES: Array[Vector3] = [Vector3(62, 18, 82), Vector3(20, 9, 88)]
## Alvos que se levantam em volta do posto de tiro.
const POP_UPS: Array[Vector3] = [Vector3(-6, 0, -24), Vector3(30, 0, -8), Vector3(-62, 0, 30),
	Vector3(-118, 0, -60), Vector3(60, 0, -34), Vector3(-20, 0, -86)]
## Alvos que correm em trilhos: centro, direção, meia extensão e velocidade.
const RAILS: Array[Dictionary] = [
	{"at": Vector3(0, 0, -19), "along": Vector3.BACK, "reach": 13.0, "pace": 5.0},
	{"at": Vector3(34, 0, -18), "along": Vector3.BACK, "reach": 16.0, "pace": 7.0},
	{"at": Vector3(66, 0, -17), "along": Vector3.BACK, "reach": 17.0, "pace": 8.0},
	{"at": Vector3(95, 0, -22), "along": Vector3.BACK, "reach": 20.0, "pace": 6.0},
	{"at": Vector3(48, 0, -42), "along": Vector3.RIGHT, "reach": 30.0, "pace": 9.0}]
## Morros da pista: centro, meia extensão, meio topo plano e altura.
const BUMPS: Array[Dictionary] = [
	{"at": Vector2(-56, -100), "half": Vector2(14, 10), "flat": Vector2(0.5, 5.5), "h": 2.6},
	{"at": Vector2(60, -100), "half": Vector2(5, 10), "flat": Vector2(0.2, 5.5), "h": 0.8},
	{"at": Vector2(70, -100), "half": Vector2(5, 10), "flat": Vector2(0.2, 5.5), "h": 0.8},
	{"at": Vector2(80, -100), "half": Vector2(5, 10), "flat": Vector2(0.2, 5.5), "h": 0.8},
	{"at": Vector2(-6, -58), "half": Vector2(16, 11), "flat": Vector2(1.5, 5.5), "h": 3.4},
	{"at": Vector2(121, -22), "half": Vector2(7, 40), "flat": Vector2(1.5, 30), "h": 3.6}]

const CELL := 2.5
const GRASS := Color("777e56")
const DIRT := Color("9a8560")
const CONCRETE := Color("b7b49b")
const ASPHALT := Color("393f41")
const STEEL := Color("27353a")
const OLIVE := Color("545e49")
const GOLD := Color("f6b63e")
const WHITE := Color("eee9d5")
const CONE := Color("e2662b")

## O que o tanque derruba, refeito a cada volta.
var _props: Node3D
var _solid: StaticBody3D


## Se (x, z) do mapa está no campo ou no aterro, com uma folga em volta.
static func covers(x: float, z: float, margin := 0.0) -> bool:
	var p := Vector2(x - ORIGIN.x, z - ORIGIN.z)
	if absf(p.x) <= HALF.x + margin and absf(p.y) <= HALF.y + margin:
		return true
	return p.x >= SHORE - margin and p.x < 0.0 and absf(p.y - GATE_Z) <= ROAD + margin


static func height(x: float, z: float) -> float:
	return ORIGIN.y + relief(x - ORIGIN.x, z - ORIGIN.z)


## Altura dos morros da pista, em coordenadas locais.
static func relief(x: float, z: float) -> float:
	var h := 0.0
	for b in BUMPS:
		h = maxf(h, b.h * _ramp(absf(x - b.at.x), b.flat.x, b.half.x) * _ramp(absf(z - b.at.y), b.flat.y, b.half.y))
	return h


static func _ramp(d: float, level: float, end: float) -> float:
	return 0.5 + 0.5 * cos(PI * clampf((d - level) / (end - level), 0.0, 1.0))


## Ponto do campo no mapa, apoiado no chão; o y de `at` conta a partir dele.
static func spot(at: Vector3) -> Vector3:
	return ORIGIN + at + Vector3.UP * relief(at.x, at.z)


func _ready() -> void:
	position = ORIGIN
	_solid = Kit.body(self, Vector3.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	_build_ground(rng)
	_build_shore(rng)
	_build_gate()
	_build_booth()
	_build_track()
	_build_air_course()
	_build_rails()
	_scenery(rng)
	renew()


## Volta a pôr de pé os cones, as caixas e a cerca.
func renew() -> void:
	if _props:
		_props.queue_free()
	_props = Node3D.new()
	add_child(_props)
	for i in 4:
		var gate := GATES[i]
		for side: float in [-1.0, 1.0]:
			_cone(gate.x + side * GATE_HALF, gate.y)
	for gate: Vector2 in [GATES[10], GATES[11]]:
		for side: float in [-1.0, 1.0]:
			_cone(gate.x, gate.y + side * GATE_HALF)
	for i in 3:
		for k in 2 - i % 2:
			_crate(Vector3(-18 + i * 0.7, 0.55, -103.2 + i * 3.0 + k * 1.3))
	for i in 3:
		var fence := Crushable.make(_props, Vector3(18, 0, -65.5 + i * 4.4), PI / 2.0, false)
		for y: float in [0.45, 0.95]:
			Kit.box(fence, Vector3(4.2, 0.16, 0.08), Vector3(0, y, 0), WHITE)
		for x: float in [-1.8, 0.0, 1.8]:
			Kit.box(fence, Vector3(0.16, 1.2, 0.16), Vector3(x, 0.6, 0), OLIVE)
		_shape(fence, Vector3(4.2, 1.2, 0.3), Vector3(0, 0.6, 0))


func _cone(x: float, z: float) -> void:
	var c := Crushable.make(_props, Vector3(x, relief(x, z), z), 0.0, false)
	Kit.box(c, Vector3(0.62, 0.06, 0.62), Vector3(0, 0.03, 0), CONE.darkened(0.3))
	Kit.cylinder(c, 0.05, 0.24, 0.85, Vector3(0, 0.46, 0), CONE)
	Kit.cylinder(c, 0.115, 0.165, 0.2, Vector3(0, 0.52, 0), WHITE)
	_shape(c, Vector3(0.5, 0.9, 0.5), Vector3(0, 0.45, 0))
	c.crushed.connect(cone_down.emit)


func _crate(at: Vector3) -> void:
	var c := Crushable.make(_props, at - Vector3.UP * 0.55, 0.06 * at.z, false)
	Kit.box(c, Vector3.ONE * 1.1, Vector3(0, 0.55, 0), Color("8a6f45"))
	for y: float in [0.2, 0.9]:
		Kit.box(c, Vector3(1.14, 0.14, 1.14), Vector3(0, y, 0), Color("5f4c30"))
	_shape(c, Vector3.ONE * 1.1, Vector3(0, 0.55, 0))


func _shape(target: Node3D, size: Vector3, at: Vector3) -> void:
	var s := BoxShape3D.new()
	s.size = size
	Kit.collider(target, s, at)


# --- Terreno -----------------------------------------------------------------

## O relevo é só vegetação e terra batida: a cor de cada face depende da distância até a pista.
func _build_ground(rng: RandomNumberGenerator) -> void:
	var nx := int(HALF.x * 2.0 / CELL)
	var nz := int(HALF.y * 2.0 / CELL)
	var grid := PackedVector3Array()
	for ix in nx + 1:
		for iz in nz + 1:
			var x := -HALF.x + ix * CELL
			var z := -HALF.y + iz * CELL
			grid.append(Vector3(x, relief(x, z), z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in nx:
		for iz in nz:
			var k := ix * (nz + 1) + iz
			var a := grid[k]
			var b := grid[k + nz + 1]
			var c := grid[k + 1]
			var d := grid[k + nz + 2]
			for face: Array in [[a, b, d], [a, d, c]]:
				var mid: Vector3 = (face[0] + face[1] + face[2]) / 3.0
				var color := GRASS.lerp(DIRT, smoothstep(8.5, 5.0, _track_distance(Vector2(mid.x, mid.z))))
				st.set_color(color.lightened(rng.randf() * 0.045))
				st.set_normal((face[2] - face[0]).cross(face[1] - face[0]).normalized())
				for v: Vector3 in face:
					st.add_vertex(v)
	var shape := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	var ground := Kit.body(self, Vector3.ZERO)
	# O tanque se apoia pela altura do relevo; só o resto esbarra na malha.
	ground.collision_layer = Game.LAYER_WORLD | Game.LAYER_GROUND
	Kit.mesh(ground, shape, Vector3.ZERO, m).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Kit.collider(ground, shape.create_trimesh_shape(), Vector3.ZERO)
	Kit.box(self, Vector3(HALF.x * 2.0, 7, HALF.y * 2.0), Vector3(0, -3.8, 0), GRASS.darkened(0.12))


static func _track_distance(p: Vector2) -> float:
	var best := INF
	var from := Vector2(TANK_STAND.x, TANK_STAND.z)
	for i in GATES.size() + 1:
		var to := GATES[i] if i < GATES.size() else Vector2(FIRING.x, FIRING.z)
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, from, to)))
		from = to
	return best


func _build_shore(rng: RandomNumberGenerator) -> void:
	for side: float in [-1.0, 1.0]:
		_wall(Vector3(0, 0, side * (HALF.y - 0.4)), Vector3(HALF.x * 2.0, 1.5, 0.65))
		if side > 0.0:
			_wall(Vector3(HALF.x - 0.4, 0, 0), Vector3(0.65, 1.5, HALF.y * 2.0))
		else:
			for ends: Vector2 in [Vector2(-HALF.y, GATE_Z - ROAD), Vector2(GATE_Z + ROAD, HALF.y)]:
				_wall(Vector3(0.4 - HALF.x, 0, (ends.x + ends.y) / 2.0), Vector3(0.65, 1.5, ends.y - ends.x))
		for i in range(-120, 121, 16):
			Kit.rock(self, Vector3(i, -3, side * (HALF.y + 2)), Vector3(8, rng.randf_range(2.2, 4), 6), Color("747067"), rng)
		for i in range(-104, 105, 16):
			if side > 0.0 or absf(i - GATE_Z) > 13.0:
				Kit.rock(self, Vector3(side * (HALF.x + 2), -3, i), Vector3(6, rng.randf_range(2.2, 4), 8), Color("747067"), rng)
	# Aterro
	var wide := SHORE + HALF.x
	var mid := Vector3((SHORE - HALF.x) / 2.0, 0, GATE_Z)
	Kit.solid_box(_solid, Vector3(-wide + 3.0, 7, ROAD * 2.0), mid + Vector3.DOWN * 3.5, GRASS)
	Kit.box(self, Vector3(-wide + 10.0, 0.02, 6), mid + Vector3.UP * 0.03, ASPHALT)
	for side: float in [-1.0, 1.0]:
		_wall(mid + Vector3.BACK * side * (ROAD - 0.2), Vector3(-wide + 1.0, 1.5, 0.45))
		for i in 3:
			Kit.rock(self, mid + Vector3(-10 + i * 10, -3, side * (ROAD + 2.5)), Vector3(6, 2.6, 4), Color("747067"), rng)


## Mureta baixa com um limite invisível por cima, como na ilha da base.
func _wall(at: Vector3, span: Vector3) -> void:
	Kit.solid_box(_solid, span, at + Vector3.UP * 0.1, CONCRETE)
	var limit := Kit.body(self, at)
	limit.collision_layer = Game.LAYER_LIMIT
	_shape(limit, Vector3(span.x, 7, span.z), Vector3(0, 3, 0))


func _build_gate() -> void:
	var x := 0.4 - HALF.x
	# O jogador passa entre os balizadores; o tanque, não.
	for i in 5:
		var z := GATE_Z - 4.0 + i * 2.0
		Kit.solid_box(_solid, Vector3(0.32, 1.1, 0.32), Vector3(x, 0.55, z), GOLD)
		Kit.box(self, Vector3(0.34, 0.2, 0.34), Vector3(x, 0.8, z), STEEL)
	for side: float in [-1.0, 1.0]:
		Kit.solid_box(_solid, Vector3(0.5, 6, 0.5), Vector3(x, 3, GATE_Z + side * (ROAD + 0.2)), STEEL)
	Kit.box(self, Vector3(0.4, 0.4, ROAD * 2.0 + 1.0), Vector3(x, 5.9, GATE_Z), STEEL)
	add_child(BaseInterior.sign_board("CAMPO DE INSTRUÇÃO", Vector3(x - 0.3, 5.0, GATE_Z), -PI / 2.0, 1.2, GOLD))


# --- Instalações -------------------------------------------------------------

func _build_booth() -> void:
	var at := BOOTH
	Kit.box(self, Vector3(13, 0.02, 11), at + Vector3(0, 0.02, 0.5), ASPHALT)
	Kit.solid_box(_solid, Vector3(12, 4.4, 0.4), at + Vector3(0, 2.2, -4), CONCRETE)
	for x: float in [-5.8, 5.8]:
		Kit.solid_box(_solid, Vector3(0.4, 4.4, 5), at + Vector3(x, 2.2, -1.5), CONCRETE)
		Kit.solid_box(_solid, Vector3(0.3, 4.4, 0.3), at + Vector3(x, 2.2, 4), STEEL)
	Kit.box(self, Vector3(13, 0.5, 9.6), at + Vector3(0, 4.5, 0), OLIVE)
	Kit.box(self, Vector3(12.9, 0.16, 0.1), at + Vector3(0, 4.5, 4.82), GOLD)
	add_child(BaseInterior.sign_board("INSTRUÇÃO DE VEÍCULOS", at + Vector3(0, 3.75, 4.75), 0.0, 0.95))
	# Balcão do instrutor e quadro com o desenho da pista
	Kit.solid_box(_solid, Vector3(3.6, 1.0, 1.1), at + Vector3(0, 0.5, 0), STEEL)
	Kit.box(self, Vector3(3.7, 0.08, 1.2), at + Vector3(0, 1.0, 0), GOLD)
	Kit.box(self, Vector3(7.4, 2.5, 0.08), at + Vector3(0, 2.2, -3.75), Color("24413a"))
	var last := Vector2(TANK_STAND.x, TANK_STAND.z)
	for gate in GATES:
		var a := _chalk(last)
		var b := _chalk(gate)
		var line := Kit.box(self, Vector3(a.distance_to(b) + 0.03, 0.035, 0.02), at + (a + b) / 2.0, WHITE)
		line.rotation.z = atan2(b.y - a.y, b.x - a.x)
		last = gate
	for zone in ZONES + RINGS:
		Kit.box(self, Vector3(0.09, 0.09, 0.02), at + _chalk(Vector2(zone.x, zone.z)), GOLD)
	_crew(at + Vector3(0, 0, -1.1), Crew.KHAKI, Crew.Pose.STAND, PI)
	_crew(at + Vector3(-4.4, 0, 1.6), Crew.WHITE, Crew.Pose.WATCH, -PI / 2.0)
	# Vaga do tanque
	Kit.box(self, Vector3(7, 0.02, 10), TANK_STAND + Vector3.UP * 0.03, ASPHALT)
	for x: float in [-3.1, 3.1]:
		Kit.box(self, Vector3(0.16, 0.02, 10), TANK_STAND + Vector3(x, 0.05, 0), GOLD)
	_post("TANQUE", TANK_STAND + Vector3(-5, 0, 4.4), 0.0)
	_crew(TANK_STAND + Vector3(-5.4, 0, 1), Crew.GREEN, Crew.Pose.KNEEL, -PI / 2.0)
	_pad(PAD_A, "A")
	_pad(PAD_B, "B")
	_post("HELICÓPTERO", PAD_A + Vector3(-3, 0, -9.4), 0.0)
	_crew(PAD_A + Vector3(9.4, 0, 7), Crew.YELLOW, Crew.Pose.SIGNAL, 0.9)
	# Torre de observação
	var tower := Vector3(-122, 0, -30)
	for x: float in [-1.8, 1.8]:
		for z: float in [-1.8, 1.8]:
			Kit.solid_box(_solid, Vector3(0.35, 9, 0.35), tower + Vector3(x, 4.5, z), STEEL)
	Kit.box(self, Vector3(5.4, 0.4, 5.4), tower + Vector3.UP * 7.2, OLIVE)
	Kit.box(self, Vector3(5, 1.0, 5), tower + Vector3.UP * 7.8, CONCRETE)
	Kit.box(self, Vector3(4.6, 1.3, 4.6), tower + Vector3.UP * 8.9, Color("255061"))
	Kit.box(self, Vector3(6, 0.4, 6), tower + Vector3.UP * 9.8, STEEL)


## Ponto da pista no quadro do pavilhão.
func _chalk(p: Vector2) -> Vector3:
	return Vector3(p.x * 0.026, 2.2 - (p.y + 5.0) * 0.0105, -3.69)


func _post(text: String, at: Vector3, yaw: float) -> void:
	Kit.solid_box(_solid, Vector3(0.12, 2.1, 0.12), at + Vector3.UP * 1.05, STEEL)
	add_child(BaseInterior.sign_board(text, at + Vector3(0, 2.2, 0), yaw, 0.6))


func _pad(at: Vector3, letter: String) -> void:
	Kit.cylinder(self, 8, 8, 0.06, at, ASPHALT, Vector3.ZERO, 32)
	Kit.cylinder(self, 6.9, 6.9, 0.075, at, WHITE, Vector3.ZERO, 32)
	Kit.cylinder(self, 6.6, 6.6, 0.09, at, ASPHALT, Vector3.ZERO, 32)
	var mark := Label3D.new()
	mark.text = letter
	mark.font = load(MenuScreen.TITLE_FONT)
	mark.font_size = 200
	mark.pixel_size = 0.03
	mark.outline_size = 0
	mark.modulate = GOLD
	mark.shaded = true
	mark.position = at + Vector3.UP * 0.07
	mark.rotation = Vector3(-PI / 2.0, 0, 0)
	add_child(mark)


func _build_track() -> void:
	# Slalom, com barreiras do lado contrário de cada passagem
	for at: Vector3 in [Vector3(-107, 0, -34), Vector3(-93.5, 0, -56), Vector3(-107, 0, -78)]:
		_barrier(at, 10.0, 0.0)
	# Corredor estreito
	for side: float in [-1.0, 1.0]:
		_barrier(Vector3(27, 0, -100 + side * 3.6), 26.0, 0.0)
	# Zigue-zague antes do morro
	_barrier(Vector3(60, 0, -61.8), 9.0, PI / 2.0)
	_barrier(Vector3(36, 0, -54.4), 9.0, PI / 2.0)
	for i in 6:
		_tires(Vector3(112, 0, -96 + i * 2.4))
	Kit.box(self, Vector3(9, 0.02, 9), FIRING + Vector3.UP * 0.03, ASPHALT)
	for x: float in [-4.3, 4.3]:
		Kit.box(self, Vector3(0.16, 0.02, 9), FIRING + Vector3(x, 0.05, 0), GOLD)
	_post("POSTO DE TIRO", FIRING + Vector3(0, 0, 6.4), 0.0)


## Barreira de concreto com faixas, no comprimento `long`.
func _barrier(at: Vector3, long: float, yaw: float) -> void:
	var b := Kit.body(self, at, yaw)
	Kit.solid_box(b, Vector3(long, 1.1, 0.6), Vector3(0, 0.55, 0), CONCRETE)
	Kit.box(b, Vector3(long + 0.05, 0.2, 0.9), Vector3(0, 0.1, 0), CONCRETE.darkened(0.2))
	var bands := int(long / 2.5)
	for i in bands:
		Kit.box(b, Vector3(1.1, 0.3, 0.64), Vector3((i + 0.5 - bands / 2.0) * 2.5, 0.82, 0), CONE)


func _tires(at: Vector3) -> void:
	for i in 3:
		Kit.cylinder(self, 0.58, 0.58, 0.32, at + Vector3.UP * (0.17 + i * 0.33), Color(0.13, 0.13, 0.13), Vector3.ZERO, 9)
	_shape(_solid, Vector3(1.1, 1.0, 1.1), at + Vector3.UP * 0.5)


## Postes ao lado das argolas, o pórtico e o prédio que o helicóptero contorna.
func _build_air_course() -> void:
	for i: int in [1, 2, 3, 6, 8]:
		var at := RINGS[i]
		var before := RINGS[i - 1]
		var after := RINGS[i + 1] if i + 1 < RINGS.size() else at * 2.0 - before
		var way := after - before
		var aside := Vector3(way.z, 0, -way.x).normalized()
		var tall := at.y + 7.0
		for side: float in [-1.0, 1.0]:
			var foot := Vector3(at.x, 0, at.z) + aside * side * 11.0
			Kit.solid_box(_solid, Vector3(1.3, tall, 1.3), foot + Vector3.UP * tall / 2.0, CONCRETE)
			for k in 3:
				Kit.box(self, Vector3(1.36, 1.2, 1.36), foot + Vector3.UP * (tall - 0.7 - k * 2.6), CONE)
			_lamp(foot + Vector3.UP * (tall + 0.25))
	for z: float in [-3.0, 23.0]:
		Kit.solid_box(_solid, Vector3(1.4, 17, 1.4), Vector3(48, 8.5, z), STEEL)
	Kit.solid_box(_solid, Vector3(1.8, 1.8, 28), Vector3(48, 18, 10), CONE)
	for z: float in [-3.0, 10.0, 23.0]:
		_lamp(Vector3(48, 19.1, z))
	var house := Vector3(2, 0, 15)
	Kit.solid_box(_solid, Vector3(10, 17, 8), house + Vector3.UP * 8.5, CONCRETE)
	Kit.box(self, Vector3(10.6, 0.6, 8.6), house + Vector3.UP * 17.1, OLIVE)
	for floor_y: float in [3.2, 7.4, 11.6]:
		for x: float in [-3.2, 0.0, 3.2]:
			Kit.box(self, Vector3(1.7, 1.9, 8.1), house + Vector3(x, floor_y, 0), STEEL)
		Kit.box(self, Vector3(10.1, 1.9, 1.7), house + Vector3(0, floor_y, 0), STEEL)
	_lamp(house + Vector3.UP * 17.7)


func _lamp(at: Vector3) -> void:
	Kit.box(self, Vector3.ONE * 0.5, at, Color.RED).material_override = Kit.mat(Color(1.0, 0.2, 0.1), 3.0)


func _build_rails() -> void:
	for r in RAILS:
		var along: Vector3 = r.along
		var span: float = r.reach * 2.0 + 5.0
		var aside := Vector3(along.z, 0, along.x)
		for side: float in [-0.9, 0.9]:
			Kit.box(self, along * span + aside * 0.16 + Vector3.UP * 0.1, r.at + aside * side + Vector3.UP * 0.05, STEEL)
		for end: float in [-1.0, 1.0]:
			Kit.box(self, aside * 2.6 + along * 0.5 + Vector3.UP * 0.7, r.at + along * end * span / 2.0 + Vector3.UP * 0.35, GOLD)
	for p in POP_UPS:
		Kit.box(self, Vector3(5, 0.03, 3), p + Vector3.UP * (relief(p.x, p.z) + 0.03), ASPHALT)


func _crew(at: Vector3, color: Color, pose: Crew.Pose, yaw := 0.0) -> void:
	var c := Crew.new(color, pose)
	c.position = at
	c.rotation.y = yaw
	add_child(c)


func _scenery(rng: RandomNumberGenerator) -> void:
	for i in 34:
		var at := Vector3(rng.randf_range(-120, 70), 0, rng.randf_range(102, 111)) if i % 2 \
			else Vector3(rng.randf_range(-126, -119), 0, rng.randf_range(62, 100) if i % 4 else rng.randf_range(-110, -66))
		var h := rng.randf_range(4, 7.5)
		Kit.solid_box(_solid, Vector3(0.5, h, 0.5), at + Vector3.UP * h / 2.0, Color("594e3d"))
		Kit.cylinder(self, 0.45, 2.8, h, at + Vector3.UP * h, OLIVE.lightened(rng.randf() * 0.15))
	# Bandeiras ao longo da entrada
	for i in 4:
		var foot := Vector3(-124 + i * 7, 0, 33.5)
		Kit.solid_box(_solid, Vector3(0.12, 5, 0.12), foot + Vector3.UP * 2.5, STEEL)
		Kit.box(self, Vector3(1.6, 0.9, 0.05), foot + Vector3(0.85, 4.4, 0), [GOLD, OLIVE][i % 2])
