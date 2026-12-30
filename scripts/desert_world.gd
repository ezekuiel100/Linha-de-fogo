class_name DesertWorld
extends World
## Deserto: acampamento murado no centro, com aldeia, posto de controle, oásis, depósito
## e forte em ruínas em volta. Um leito seco separa a zona de pouso, a oeste, do resto.

const CAMP := Vector2(0, -20)
## Zona de pouso do helicóptero: o terreno é aplainado em volta.
const LANDING := Vector2(-112, 14)
const SOUTH_STOP := Vector2(4.4, 124)
const ROAD_START := Vector2(4.4, 134)
const VILLAGE := Vector2(-34, 74)
const DEPOT := Vector2(100, -36)
const OASIS := Vector2(80, 66)
const FORT := Vector2(-28, -106)
const CRASH := Vector2(-112, 92)
## Áreas aplainadas: centro e raio.
const PADS := [[LANDING, 10.0], [Vector2(4.4, 131), 11.0], [VILLAGE, 22.0], [DEPOT, 21.0],
	[OASIS, 17.0], [FORT, 13.0], [CRASH, 12.0]]
## Estradas de terra: a do sul contorna a rocha, e a do oeste cruza o leito seco.
const ROADS := [
	[Vector2(4.4, 180), Vector2(4.4, 108), Vector2(13, 95), Vector2(15, 84), Vector2(9, 72), Vector2(4, 58),
		Vector2(1.5, 25), Vector2(0, 2)],
	[Vector2(9, 72), Vector2(-10, 74), Vector2(-28, 74)],
	[Vector2(15, 84), Vector2(42, 78), Vector2(66, 68)],
	[Vector2(-104, 13), Vector2(-88, 7), Vector2(-58, 6), Vector2(-46, -5), Vector2(-30, -10)],
	[Vector2(28, -27), Vector2(56, -28), Vector2(82, -35)],
]
const ROAD_COLOR := Color(0.6, 0.43, 0.27)
const PALM := Color(0.36, 0.5, 0.24)
## Rochas altas que cortam a vista entre um lugar e outro: x, z e tamanho.
const MESAS := [[2, 86, 7.5], [-52, 38, 6.0], [48, 40, 7.0], [58, 4, 6.0], [62, -66, 8.0], [22, -92, 7.0],
	[-92, -58, 8.5], [-84, 44, 6.0], [-128, 48, 6.5], [-134, -22, 6.5], [116, 14, 8.0], [36, 118, 7.0],
	[-62, 118, 7.5], [104, 112, 8.0], [104, -100, 9.0], [-104, -112, 8.0]]

## Pontos da missão (lidos por desert_mission.gd).
var radio_point := Vector3.ZERO
var docs_point := Vector3.ZERO
var docs: Node3D

## Até onde a estrada alisa o terreno, a partir do centro dela.
const ROAD_REACH := 9.0

var _broad := FastNoiseLite.new()
## Altura de cada área de PADS.
var _levels: Array[float] = []
## Só os trechos que alcançam cada quadrado do mapa, na ordem das estradas.
const ROAD_CELL := 24.0
var _stretches: Dictionary[Vector2i, Array] = {}
var _mast: StaticBody3D
var _cabinet: StaticBody3D


func _configure() -> void:
	dirt = SAND_DARK
	weak_sandbags = true
	# Evita sobreposição de arestas na malha de navegação da infantaria.
	# Com 0,5 a malha fecha as portas das casas, e ninguém entra nem sai.
	nav_cell = 0.4
	nav_radius = 0.4
	player_spawn = Vector3(0, 0, 124)
	if Game.operation and Game.operation.route == Game.Plan.Route.FERRY and Game.operation.drive:
		player_spawn = Vector3(ROAD_START.x, 0, ROAD_START.y)
	if Game.operation and Game.operation.route == Game.Plan.Route.HELI:
		player_spawn = Vector3(LANDING.x + 4, 0, LANDING.y)
	half = 184.0
	limit = 150.0
	_noise.seed = 11
	_noise.frequency = 0.035
	_broad.seed = 23
	_broad.frequency = 0.012
	for pad: Array in PADS:
		_levels.append(_dunes(pad[0].x, pad[0].y))
	for road: Array in ROADS:
		for i in road.size() - 1:
			var bounds := Rect2(road[i], Vector2.ZERO).expand(road[i + 1]).grow(ROAD_REACH)
			var first := _road_cell(bounds.position)
			var last := _road_cell(bounds.end)
			var segment := [road[i], road[i + 1], bounds]
			for x in range(first.x, last.x + 1):
				for z in range(first.y, last.y + 1):
					_stretches.get_or_add(Vector2i(x, z), []).append(segment)


func _build() -> void:
	_build_camp()
	_build_compound()
	_build_approach()
	_build_checkpoint()
	_build_village()
	_build_depot()
	_build_oasis()
	_build_fort()
	_build_crash()
	_build_wilds()
	_grass(LANDING, 5.0, Color("997637"))
	_thin_out()
	if not weather.is_empty():
		_build_lights()


## Peças pequenas somem ao longe, onde ocupariam poucos pixels: o mapa tem milhares delas.
func _thin_out() -> void:
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var size := part.mesh.get_aabb().get_longest_axis_size()
		var paint := part.material_override as StandardMaterial3D
		if size < 1.0 and paint and not paint.emission_enabled:
			part.visibility_range_end = _detail_range(size)


func _detail_range(size: float) -> float:
	return maxf(size * 180.0, 40.0)


func _build_lights() -> void:
	for p: Vector3 in [Vector3(-21, 4.9, 2.5), Vector3(21, 4.9, 0.5)]:
		Night.beacon(self, p, ACCENT)
		Night.light(self, p, ACCENT, 13.0, 5.0)
	Night.light(self, Vector3(-10, 1.3, -18), Color("ff8e42"), 9.0, 3.0)
	Night.light(_cabinet, Vector3(0, 1.6, 0.6), ACCENT, 6.0, 1.5)
	for spot: Array in [[Vector2(17, 71), 2.9], [VILLAGE + Vector2(3, 1), 2.7], [VILLAGE + Vector2(-9, -7), 2.4],
			[DEPOT + Vector2(-17, 4), 3.0], [DEPOT + Vector2(4, 2), 3.0], [Vector2(27, -44), 2.6]]:
		var p := ground(spot[0].x, spot[0].y, spot[1])
		Night.beacon(self, p, ACCENT)
		Night.light(self, p, ACCENT, 12.0, 3.5)
	Night.light(self, ground(OASIS.x + 9, OASIS.y + 5, 1.2), Color("ff8e42"), 9.0, 3.0)


## Dunas antes das obras: planas no acampamento, cada vez mais altas longe dele.
func _dunes(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := (_noise.get_noise_2d(x, z) + 0.25) * 3.2 * smoothstep(50.0, 66.0, p.distance_to(CAMP))
	return h + _swell(p) + 9.0 * (1.0 - smoothstep(13.0, 38.0, p.distance_to(FORT)))


## Só as ondulações largas, que as estradas acompanham.
func _swell(p: Vector2) -> float:
	return _broad.get_noise_2d(p.x, p.y) * 9.0 * smoothstep(66.0, 105.0, p.distance_to(CAMP))


func _road_cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / ROAD_CELL), floori(p.y / ROAD_CELL))


## Ponto mais próximo no centro de uma estrada, ou INF se não houver nenhuma por perto.
func _road_near(p: Vector2) -> Vector2:
	var cell := _road_cell(p)
	if not _stretches.has(cell):
		return Vector2.INF
	var best := Vector2.INF
	var nearest := ROAD_REACH
	for part: Array in _stretches[cell]:
		if part[2].has_point(p):
			var q := Geometry2D.get_closest_point_to_segment(p, part[0], part[1])
			var d := p.distance_to(q)
			if d < nearest:
				nearest = d
				best = q
	return best


## Centro do leito seco, que serpenteia de norte a sul a oeste do acampamento.
func wadi_x(z: float) -> float:
	return -66.0 - 7.0 * sin((z + 10.0) * 0.035)


func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := _dunes(x, z)
	var edge := maxf(absf(x), absf(z))
	if edge > 140.0:
		h += smoothstep(140.0, 172.0, edge) * (13.0 + _noise.get_noise_2d(x * 2.0, z * 2.0) * 12.0)
	# A estrada passa entre as dunas. A faixa plana inclui os vértices vizinhos,
	# para as rodas assentarem nos triângulos do piso.
	var road := _road_near(p)
	if road != Vector2.INF:
		h = lerpf(_swell(road) + 0.4 * smoothstep(50.0, 66.0, road.distance_to(CAMP)), h,
			smoothstep(4.0, ROAD_REACH, p.distance_to(road)))
	for i in PADS.size():
		var d := p.distance_to(PADS[i][0])
		var r: float = PADS[i][1]
		if d < r * 1.6:
			h = lerpf(_levels[i], h, smoothstep(r, r * 1.6, d))
	# O aterro da estrada do oeste interrompe o leito seco e permite atravessar de veículo.
	var bank := absf(x - wadi_x(z))
	if bank < 12.5:
		h -= 3.6 * (1.0 - smoothstep(3.0, 12.5, bank)) * smoothstep(5.0, 14.5, absf(z - 6.0))
	var pond := p.distance_to(OASIS)
	return h - 1.3 * (1.0 - smoothstep(3.0, 8.5, pond))


func _tint(normal: Vector3, center: Vector3) -> Color:
	var p := Vector2(center.x, center.z)
	var sand := super(normal, center)
	var road := _road_near(p)
	if road != Vector2.INF and p.distance_to(road) < 2.7:
		return ROAD_COLOR
	if p.distance_to(OASIS) < 14.0:
		return PALM.lerp(sand, smoothstep(8.0, 14.0, p.distance_to(OASIS)))
	if absf(p.x - wadi_x(p.y)) < 5.0 and absf(p.y - 6.0) > 9.0:
		return STONE.lerp(sand, 0.25)
	return sand


func mast_base() -> Vector3:
	return _mast.global_position


func drop_mast() -> void:
	var burnt := Color(0.13, 0.12, 0.11)
	var wreck := Kit.body(self, _cabinet.position)
	Kit.solid_box(wreck, Vector3(1.2, 0.45, 0.6), Vector3(0.05, 0.2, 0), burnt, Vector3(0.05, 0.12, 0.06))
	for i in 5:
		Kit.box(wreck, Vector3(0.5, 0.06, 0.35), Vector3(cos(i * 1.9) * 1.3, 0.05, sin(i * 1.9) * 1.1 + 0.4),
			burnt.lightened(i * 0.04), Vector3(0.1 * i, i * 1.3, 0.12))
	_cabinet.queue_free()
	_mast.collision_layer = 0
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(_mast, "rotation", Vector3(-PI / 2.0 - 0.02, 0.0, 0.05), 2.1) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		Sfx.play_at("explosion", _mast.global_position + Vector3(0, 0, -6), -4.0, 200.0)
		for i in 5:
			Fx.root.impact(_mast.global_position + Vector3(0, 0, -2.0 - i * 2.4), Vector3.UP, SAND))


func _build_camp() -> void:
	_house(Vector3(-13, 0, -31), 0.0, 9.0, 7.0)
	_docs_table(_house(Vector3(13, 0, -33), -0.25, 8.0, 6.5))
	_house(Vector3(17, 0, -14), -PI / 2.0, 7.0, 6.0)

	_tent(Vector3(-17, 0, -15), PI / 2.0)
	_tent(Vector3(-17, 0, -8), PI / 2.0)

	_tower(Vector3(-21, 0, 1))
	_tower(Vector3(21, 0, -1))

	# Sacos de areia na entrada e no pátio.
	_sandbags(Vector3(-9, 0, 4), 0.1, 6.0)
	_sandbags(Vector3(9, 0, 4), -0.1, 6.0)
	_sandbags(Vector3(-3, 0, -9), 0.0, 4.0)
	_sandbags(Vector3(6, 0, -12), PI / 2.0, 4.0)
	_sandbags(Vector3(-6, 0, -20), PI / 2.0, 4.0)

	_container(Vector3(4, 0, -24), 0.35, Color(0.62, 0.3, 0.2))
	_container(Vector3(-26, 0, -24), PI / 2.0, Color(0.25, 0.4, 0.44))
	_truck(Vector3(8, 0, -4), 0.8)

	_crates(Vector3(-2, 0, -15), 3)
	_crates(Vector3(11, 0, -20), 4)
	_crates(Vector3(-11, 0, -3), 3)
	_crates(Vector3(0, 0, -36), 4)

	_ammo_crate(Vector3(-9, 0, -12))
	_ammo_crate(Vector3(4, 0, -31))

	_radio_station(Vector3(-3, 0, -29))

	# Fogueira
	for i in 7:
		var a := TAU * i / 7.0
		Kit.box(self, Vector3(0.35, 0.25, 0.3), Vector3(-10 + cos(a) * 0.7, 0.1, -18 + sin(a) * 0.7), STONE, Vector3(0, a, 0))
	Kit.cylinder(self, 0.0, 0.32, 0.8, Vector3(-10, 0.4, -18), Color.ORANGE, Vector3.ZERO, 5).material_override = Kit.mat(Color(1.0, 0.45, 0.1), 3.0)


## Muro em volta do acampamento, com o sul aberto, portões a leste e a oeste e uma brecha
## ao norte. Os panos cedem a foguetes e granadas, como as paredes das casas.
func _build_compound() -> void:
	for line: Array in [[Vector2(-37, 3), Vector2(-25, 3)], [Vector2(25, 2), Vector2(37, 2)],
			[Vector2(-37, 3), Vector2(-37, -4)], [Vector2(-37, -16), Vector2(-37, -58)],
			[Vector2(37, 2), Vector2(37, -21)], [Vector2(37, -34), Vector2(37, -58)],
			[Vector2(-37, -58), Vector2(-7, -58)], [Vector2(3, -58), Vector2(37, -58)]]:
		_perimeter(line[0], line[1])
	for i in 6:
		var s := _rng.randf_range(0.35, 0.7)
		Kit.rock(self, Vector3(-6.0 + (i % 2) * 7.5 + _rng.randf(), s * 0.3, -59.5 + i * 0.6), Vector3(s * 1.4, s, s), CLAY_DARK, _rng)

	# Alojamentos, oficina e gerador no fundo.
	_house(Vector3(-24, 0, -49), 0.0, 10.0, 6.5)
	_house(Vector3(-10, 0, -50), 0.0, 7.5, 6.0)
	_shelter(Vector3(27, 0, -49), 0.0, 13.0, 8.0)
	_truck(Vector3(23.5, 0, -48.5), PI)
	_drums(Vector3(32, 0, -51))
	_crates(Vector3(31.5, 0, -46.5), 4)
	_drums(Vector3(10, 0, -52.5))
	var power := Kit.body(self, Vector3(7, 0, -52))
	Kit.solid_box(power, Vector3(2.6, 1.6, 1.5), Vector3(0, 0.8, 0), METAL)
	Kit.box(power, Vector3(2.0, 0.7, 0.05), Vector3(0, 0.95, 0.78), Color(0.14, 0.15, 0.16))
	Kit.cylinder(power, 0.09, 0.09, 0.9, Vector3(0.9, 1.95, 0), METAL.darkened(0.3))
	_water_tower(Vector3(-32, 0, -37))
	_tower(Vector3(-33, 0, -54))
	_sandbags(Vector3(-33, 0, -7), PI / 2.0, 4.0)
	_sandbags(Vector3(33, 0, -31), PI / 2.0, 4.0)
	_sandbags(Vector3(-2, 0, -53), 0.0, 5.0)
	_container(Vector3(31, 0, -14), PI / 2.0, Color(0.42, 0.44, 0.3))
	_crates(Vector3(-22, 0, -41), 3)
	_ammo_crate(Vector3(-4, 0, -45))


## Panos de alvenaria entre pilares, no comprimento que couber.
func _perimeter(from: Vector2, to: Vector2) -> void:
	const H := 2.5
	var count := maxi(roundi(from.distance_to(to) / 4.5), 1)
	var along := (to - from) / count
	var yaw := atan2(-along.y, along.x)
	for i in count + 1:
		var post := from + along * i
		var b := Kit.body(self, ground(post.x, post.y), yaw)
		Kit.solid_box(b, Vector3(0.55, H + 0.3, 0.55), Vector3(0, (H + 0.3) / 2.0, 0), CLAY_DARK)
		if i == count:
			break
		var panel := Kit.body(self, ground(post.x + along.x / 2.0, post.y + along.y / 2.0), yaw)
		_section(panel, Vector3(along.length() - 0.5, H, 0.32), Vector3(0, H / 2.0, 0), 0.0, CLAY.darkened(_rng.randf() * 0.07))


func _build_approach() -> void:
	# Cobertura entre a estrada do sul e o acampamento.
	for p: Vector2 in [Vector2(-5, 46), Vector2(9.5, 38), Vector2(-14, 32), Vector2(-6, 25), Vector2(18, 24),
			Vector2(-9, 17), Vector2(9, 15), Vector2(-24, 16), Vector2(28, 12)]:
		var s := _rng.randf_range(1.1, 1.9)
		Kit.rock(self, ground(p.x, p.y, s * 0.35), Vector3(s * 1.3, s, s), STONE.lightened(_rng.randf() * 0.12), _rng)
	# No acostamento, fora do caminho das rodas.
	_ammo_crate(ground(-1, 121))
	_wall_ruin(ground(-20, 24), 0.3)
	_wall_ruin(ground(14, 30), -0.5)

	# Cobertura no caminho da fuga e em volta da zona de pouso.
	for p: Vector2 in [Vector2(-46, 2), Vector2(-52, -14), Vector2(-86, 0), Vector2(-90, 15), Vector2(-99, -5),
			Vector2(-100, 27), Vector2(-102, 11), Vector2(-110, 26), Vector2(-107, 2), Vector2(-120, 4)]:
		var s := _rng.randf_range(1.1, 1.7)
		Kit.rock(self, ground(p.x, p.y, s * 0.35), Vector3(s * 1.4, s, s), STONE.lightened(_rng.randf() * 0.12), _rng)
	_wall_ruin(ground(-100.5, 18), PI / 2.0)
	_wall_ruin(ground(-117, 0), 0.4)
	_ammo_crate(ground(-117, 23))


## Barreira na estrada do sul. A passagem fica livre para os veículos.
func _build_checkpoint() -> void:
	_sandbags(ground(3.5, 76), 0.1, 4.0)
	_sandbags(ground(17.5, 77), -0.2, 4.0)
	_sandbags(ground(-3, 69), PI / 2.0, 4.0)
	var hut := Kit.body(self, ground(17, 70))
	Kit.solid_box(hut, Vector3(2.6, 1.1, 2.6), Vector3(0, 0.45, 0), CLAY)
	for x: float in [-1.15, 1.15]:
		for z: float in [-1.15, 1.15]:
			Kit.solid_box(hut, Vector3(0.25, 1.5, 0.25), Vector3(x, 1.7, z), WOOD)
	Kit.solid_box(hut, Vector3(3.2, 0.18, 3.2), Vector3(0, 2.5, 0), CANVAS)
	# Cancela erguida: só enfeite.
	var gate := Kit.body(self, ground(13.5, 75))
	Kit.solid_box(gate, Vector3(0.4, 1.2, 0.4), Vector3(0, 0.6, 0), METAL)
	for i in 5:
		Kit.box(gate, Vector3(1.05, 0.14, 0.1), Vector3(-0.35 - i * 0.62, 1.5 + i * 0.85, 0),
			Color(0.75, 0.16, 0.12) if i % 2 == 0 else Color(0.9, 0.88, 0.82), Vector3(0, 0, -0.94))
	_drums(ground(20, 74))
	_ammo_crate(ground(14.5, 66.5))


## Aldeia abandonada: casas em volta de um poço, boa para cobrir o avanço pelo flanco oeste.
func _build_village() -> void:
	var at := func(x: float, z: float) -> Vector3: return ground(VILLAGE.x + x, VILLAGE.y + z)
	_house(at.call(-11, -13), 0.0, 8.0, 6.5)
	_house(at.call(2, -15), 0.12, 7.0, 6.0)
	_house(at.call(15, -8), -PI / 2.0, 7.5, 6.5)
	_house(at.call(-16, 3), PI / 2.0, 8.0, 6.5)
	_house(at.call(-6, 15), PI, 8.5, 6.5)
	_house(at.call(9, 14), PI + 0.15, 7.0, 6.0)
	for ruin: Array in [[16, 6, 1.4], [-19, -7, 0.2], [-15, 13, 1.1], [9, -20, 0.1], [21, -14, 1.5]]:
		_wall_ruin(at.call(ruin[0], ruin[1]), ruin[2])
	_well(at.call(0, 1))
	_stall(at.call(6, -7), 0.2, Color(0.7, 0.3, 0.2))
	_stall(at.call(-6, -5), -0.3, Color(0.3, 0.45, 0.5))
	_crates(at.call(9, 2), 3)
	_palm(at.call(-8, 7))
	_palm(at.call(4, 6))
	_palm(at.call(20, 2))
	_ammo_crate(at.call(-9, 1))


## Depósito de combustível: contêineres em corredores e três tanques.
func _build_depot() -> void:
	var at := func(x: float, z: float) -> Vector3: return ground(DEPOT.x + x, DEPOT.y + z)
	for z: float in [-11, -2, 7]:
		_fuel_tank(at.call(14, z))
	for box: Array in [[-5, -13, 0.0, 0], [-5, -8, 0.05, 1], [3, -10.5, PI / 2.0, 2], [-7, 8, PI / 2.0, 1], [-2, 11, 0.0, 2], [6, 13, 0.1, 0]]:
		_container(at.call(box[0], box[1]), box[2], [Color(0.62, 0.3, 0.2), Color(0.25, 0.4, 0.44), Color(0.5, 0.46, 0.3)][box[3]])
	_shelter(at.call(2, 1), 0.0, 9.0, 6.0)
	_truck(at.call(-11, -3), 0.3)
	_drums(at.call(4, 2.5))
	_drums(at.call(9, -14))
	_crates(at.call(0, 0), 4)
	_tower(at.call(-15, 9))
	_sandbags(at.call(-17, -5), PI / 2.0, 5.0)
	_sandbags(at.call(-17, 3), PI / 2.0, 4.0)
	_ammo_crate(at.call(-1, 4.5))


## Oásis: água, sombra e um pequeno posto de descanso.
func _build_oasis() -> void:
	var level := height(OASIS.x + 12, OASIS.y)
	Kit.cylinder(self, 8.0, 8.0, 0.06, Vector3(OASIS.x, level - 0.55, OASIS.y), Color(0.2, 0.42, 0.44), Vector3.ZERO, 18)
	for i in 11:
		var p := OASIS + Vector2.from_angle(TAU * i / 11.0 + _rng.randf() * 0.3) * _rng.randf_range(9.0, 14.0)
		_palm(ground(p.x, p.y))
	_grass(OASIS, 7.5, PALM.lightened(0.1))
	for t: Array in [[14, -7, 0.4], [15, 5, PI / 2.0]]:
		_tent(ground(OASIS.x + t[0], OASIS.y + t[1]), t[2])
	for i in 6:
		var a := TAU * i / 6.0
		Kit.box(self, Vector3(0.35, 0.25, 0.3), ground(OASIS.x + 9 + cos(a) * 0.7, OASIS.y + 5 + sin(a) * 0.7, 0.1), STONE, Vector3(0, a, 0))
	Kit.cylinder(self, 0.0, 0.32, 0.8, ground(OASIS.x + 9, OASIS.y + 5, 0.4), Color.ORANGE, Vector3.ZERO, 5) \
		.material_override = Kit.mat(Color(1.0, 0.45, 0.1), 3.0)
	_crates(ground(OASIS.x + 11, OASIS.y - 11), 3)
	_ammo_crate(ground(OASIS.x + 12, OASIS.y + 10))


## Forte em ruínas no morro ao norte: dali se vê o acampamento inteiro por cima do muro.
func _build_fort() -> void:
	var at := func(x: float, z: float) -> Vector3: return ground(FORT.x + x, FORT.y + z)
	var old := CLAY.lerp(STONE, 0.5)
	for part: Array in [[-7, -10, 9, 3.4, 0.0], [5, -10, 7, 2.2, 0.0], [-11, -2, 8, 2.8, PI / 2.0], [-11, 7, 5, 1.3, PI / 2.0],
			[11, -5, 7, 3.0, PI / 2.0], [11, 5, 6, 1.6, PI / 2.0], [-6, 10.5, 7, 1.1, 0.0], [6, 10.5, 6, 1.1, 0.0]]:
		var b := Kit.body(self, at.call(part[0], part[1]), part[4])
		var cells := roundi(part[2] / 2.0)
		for i in cells:
			var h: float = part[3] * _rng.randf_range(0.7, 1.1)
			Kit.solid_box(b, Vector3(part[2] / cells, h + 1.0, 0.9), Vector3((i - (cells - 1) / 2.0) * part[2] / cells, h / 2.0 - 0.5, 0), old.darkened(_rng.randf() * 0.1))
	# Torre baixa com rampa: o melhor ponto de tiro do mapa.
	var keep := Kit.body(self, at.call(-1, 0))
	Kit.solid_box(keep, Vector3(6.4, 2.6, 6.4), Vector3(-0.7, 1.1, 0), old.darkened(0.06))
	Kit.solid_box(keep, Vector3(6.6, 0.3, 3.0), Vector3(5.2, 1.0, 0), old, Vector3(0, 0, -0.41))
	for x: float in [-3.5, 2.1]:
		Kit.solid_box(keep, Vector3(0.7, 1.3, 0.6), Vector3(x, 2.65, 2.9), old)
	Kit.solid_box(keep, Vector3(2.6, 1.0, 0.6), Vector3(-0.7, 2.5, 2.9), old)
	for p: Vector2 in [Vector2(-7, 5), Vector2(-7, -5), Vector2(7, 7)]:
		var column := Kit.body(self, at.call(p.x, p.y))
		var tall := _rng.randf_range(1.6, 3.4)
		Kit.solid_box(column, Vector3(0.8, tall + 0.6, 0.8), Vector3(0, tall / 2.0 - 0.3, 0), old.lightened(0.08))
	_ammo_crate(at.call(-7.5, 1))


## Cargueiro caído a sudoeste: marco para se orientar e cobertura longe das patrulhas.
func _build_crash() -> void:
	var paint := Color(0.5, 0.53, 0.52)
	var burnt := Color(0.16, 0.15, 0.14)
	var stripe := Color(0.62, 0.3, 0.2)
	var nose := Kit.body(self, ground(CRASH.x, CRASH.y + 4, 1.3), 0.5)
	Kit.loft(nose, [Kit.hexagon(-9.0, 0.7, 0.6, -0.6), Kit.hexagon(-6.4, 2.1, 1.9), Kit.hexagon(5.0, 2.3, 2.1)] as Array[PackedVector3Array], Vector3.ZERO, paint)
	Kit.box(nose, Vector3(2.4, 0.8, 0.9), Vector3(0, 1.35, -6.5), Color(0.12, 0.16, 0.2), Vector3(0.45, 0, 0))
	Kit.loft(nose, [Kit.hexagon(1.2, 2.32, 2.12), Kit.hexagon(2.4, 2.34, 2.14)] as Array[PackedVector3Array], Vector3.ZERO, stripe)
	for s: float in [-1.0, 1.0]:
		for i in 5:
			Kit.box(nose, Vector3(0.12, 0.45, 0.5), Vector3(s * 1.83, 0.85, -4.4 + i * 1.3), Color(0.12, 0.16, 0.2), Vector3(0, 0, s * 0.45))
	# A quebra da fuselagem, com o interior escuro e chapas retorcidas.
	Kit.box(nose, Vector3(3.0, 3.2, 0.1), Vector3(0, 0, 5.02), burnt)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		Kit.box(nose, Vector3(0.9, 0.08, 1.3), Vector3(cos(a) * 1.9, sin(a) * 1.7, 5.4), paint.darkened(0.2), Vector3(sin(a) * 0.4, cos(a) * 0.4, a))
	_hull(nose, Vector3(4.2, 3.9, 14.0), Vector3(0, 0, -1.8))
	Kit.solid_box(nose, Vector3(12.0, 0.4, 3.2), Vector3(7.0, 0.9, -0.5), paint.darkened(0.08), Vector3(0, -0.15, -0.2))
	for x: float in [5.0, 8.6]:
		Kit.cylinder(nose, 0.7, 0.8, 3.0, Vector3(x, 0.95 - x * 0.14, -1.6), burnt, Vector3(PI / 2.0, 0, 0))
		Kit.box(nose, Vector3(0.24, 3.4, 0.08), Vector3(x, 0.95 - x * 0.14, -3.2), burnt.lightened(0.1), Vector3(0, 0, x))
	var tail := Kit.body(self, ground(CRASH.x + 8, CRASH.y - 9, 1.2), 1.1)
	Kit.loft(tail, [Kit.hexagon(-3.5, 2.3, 2.0), Kit.hexagon(7.0, 0.7, 0.7, 1.0)] as Array[PackedVector3Array], Vector3.ZERO, paint.darkened(0.05))
	Kit.box(tail, Vector3(3.0, 3.0, 0.1), Vector3(0, 0, -3.52), burnt)
	_hull(tail, Vector3(3.6, 3.6, 10.0), Vector3(0, 0.2, 1.4))
	Kit.solid_box(tail, Vector3(0.35, 4.4, 2.8), Vector3(0, 3.4, 5.4), stripe, Vector3(-0.25, 0, 0))
	Kit.box(tail, Vector3(8.5, 0.25, 2.0), Vector3(0, 1.7, 5.6), paint)
	var wing := Kit.body(self, ground(CRASH.x - 9, CRASH.y - 3, 0.3), 2.2)
	Kit.solid_box(wing, Vector3(8.0, 0.3, 2.4), Vector3.ZERO, paint.darkened(0.12), Vector3(0.1, 0, 0.12))
	_crates(ground(CRASH.x + 1, CRASH.y - 6), 4)
	_crates(ground(CRASH.x - 6, CRASH.y - 9), 2)
	_ammo_crate(ground(CRASH.x - 2, CRASH.y - 9))


func _hull(target: Node3D, size: Vector3, pos: Vector3) -> void:
	var s := BoxShape3D.new()
	s.size = size
	Kit.collider(target, s, pos)


## Rochedos, cactos e pedras soltas entre um lugar e outro.
func _build_wilds() -> void:
	for m: Array in MESAS:
		var s: float = m[2]
		Kit.rock(self, ground(m[0], m[1], s * 0.25), Vector3(s, s * 0.85, s * 0.9), STONE.lightened(_rng.randf() * 0.1), _rng)
		for i in 3:
			var o := Vector2.from_angle(_rng.randf() * TAU) * s * 1.05
			var r := s * _rng.randf_range(0.18, 0.32)
			if _road_near(Vector2(m[0], m[1]) + o) == Vector2.INF:
				Kit.rock(self, ground(m[0] + o.x, m[1] + o.y, r * 0.3), Vector3(r * 1.2, r, r), STONE.darkened(_rng.randf() * 0.1), _rng)
	for i in 260:
		var p := Vector2(_rng.randf_range(-146, 146), _rng.randf_range(-146, 146))
		if not _is_wild(p):
			continue
		if i % 3 == 0:
			_cactus(ground(p.x, p.y, -0.1))
		else:
			var s := _rng.randf_range(0.3, 1.5)
			Kit.rock(self, ground(p.x, p.y, s * 0.25), Vector3(s * 1.2, s * 0.9, s), STONE.darkened(_rng.randf() * 0.12), _rng)


## Fora de estradas, construções e do campo de tiro ao sul do acampamento.
func _is_wild(p: Vector2) -> bool:
	if Rect2(-42, -64, 84, 72).has_point(p) or Rect2(-6, 4, 14, 62).has_point(p) or p.distance_to(player_spawn_flat()) < 7.0:
		return false
	var road := _road_near(p)
	if road != Vector2.INF and p.distance_to(road) < 4.5:
		return false
	for pad: Array in PADS:
		if p.distance_to(pad[0]) < pad[1] + 4.0:
			return false
	return true


func player_spawn_flat() -> Vector2:
	return Vector2(player_spawn.x, player_spawn.z)


func _define_enemies() -> void:
	enemy_spawns = [
		{"pos": Vector3(-21, 4.1, 1), "tower": true, "route": []},
		{"pos": Vector3(21, 4.1, -1), "tower": true, "route": [], "kind": Enemy.Kind.SNIPER},
		{"pos": Vector3(-4, 0.1, 7), "tower": false, "route": [Vector3(-14, 0, 8), Vector3(-2, 0, 7)]},
		{"pos": Vector3(4, 0.1, 7), "tower": false, "route": [Vector3(14, 0, 8), Vector3(2, 0, 7)]},
		{"pos": Vector3(0, 0.1, -4), "tower": false, "route": [Vector3(0, 0, -5), Vector3(-7, 0, -8), Vector3(2, 0, -18)]},
		{"pos": Vector3(-11, 0.1, -16), "tower": false, "route": []},
		{"pos": Vector3(12, 0.1, -9), "tower": false, "route": [Vector3(12, 0, -9), Vector3(9, 0, -16), Vector3(12, 0, -26)]},
		# O oficial guarda os documentos dentro da casa, e o blindado ronda a antena.
		{"pos": Vector3(13.5, 0.1, -32.5), "tower": false, "route": [], "kind": Enemy.Kind.OFFICER},
		{"pos": Vector3(0, 0.1, -32), "tower": false, "route": [Vector3(-6, 0, -26), Vector3(8, 0, -28)], "kind": Enemy.Kind.HEAVY},
		{"pos": Vector3(24, 0.1, -25), "tower": false, "route": [Vector3(24, 0, -36), Vector3(24, 0, -8)]},
		# Fundo do acampamento: a torre vigia o norte.
		{"pos": Vector3(-33, 4.1, -54), "tower": true, "route": [], "yaw": 0.3},
		{"pos": Vector3(14, 0.1, -46), "tower": false, "route": [Vector3(17, 0, -44), Vector3(-16, 0, -43)]},
	]
	# Posto de controle na estrada do sul.
	_guard(Vector2(7, 71), [Vector2(9, 75), Vector2(0, 67)])
	_guard(Vector2(15, 73), [])
	_guard(Vector2(12, 63), [Vector2(16, 60), Vector2(-2, 72)])
	# Aldeia: um deles vigia do telhado da casa a leste.
	_guard(VILLAGE + Vector2(3, -3), [VILLAGE + Vector2(-9, -3), VILLAGE + Vector2(8, 4)])
	_guard(VILLAGE + Vector2(-2, 9), [VILLAGE + Vector2(4, 9), VILLAGE + Vector2(-9, 9)])
	_guard(VILLAGE + Vector2(16, 12), [VILLAGE + Vector2(19, -2), VILLAGE + Vector2(17, 20)])
	enemy_spawns.append({"pos": ground(VILLAGE.x + 15, VILLAGE.y - 8, 3.4), "tower": true, "route": []})
	# Depósito.
	enemy_spawns.append({"pos": ground(DEPOT.x - 15, DEPOT.y + 9, 4.1), "tower": true, "route": [], "yaw": PI / 2.0})
	_guard(DEPOT + Vector2(-13, -8), [DEPOT + Vector2(-13, -14), DEPOT + Vector2(-13, 4)])
	_guard(DEPOT + Vector2(9, 5), [DEPOT + Vector2(9, -8), DEPOT + Vector2(9, 9)])
	_guard(DEPOT + Vector2(1, 6), [DEPOT + Vector2(-4, 6), DEPOT + Vector2(7, 6)], Enemy.Kind.HEAVY)
	# Oásis e forte.
	_guard(OASIS + Vector2(10, 2), [OASIS + Vector2(9, -3), OASIS + Vector2(3, 11)])
	_guard(OASIS + Vector2(-10, 2), [OASIS + Vector2(-10, 5), OASIS + Vector2(-3, -11)])
	_guard(FORT + Vector2(1, 6), [FORT + Vector2(-5, 7), FORT + Vector2(5, 7)])
	_guard(FORT + Vector2(6, -5), [FORT + Vector2(5, -7), FORT + Vector2(-6, -7)])


func _guard(at: Vector2, route: Array, kind := Enemy.Kind.SOLDIER) -> void:
	enemy_spawns.append({"pos": ground(at.x, at.y, 0.1), "tower": false, "kind": kind,
		"route": route.map(func(p: Vector2) -> Vector3: return ground(p.x, p.y))})


func _docs_table(top: Vector3) -> void:
	docs_point = top + Vector3(0, 0.12, 0)
	docs = Node3D.new()
	docs.position = top
	docs.rotation.y = -0.25
	add_child(docs)
	var paper := Color(0.93, 0.9, 0.8)
	Kit.box(docs, Vector3(0.75, 0.012, 0.5), Vector3(-0.35, 0.008, 0.05), Color(0.72, 0.66, 0.48), Vector3(0, 0.1, 0))
	Kit.box(docs, Vector3(0.24, 0.05, 0.32), Vector3(0.35, 0.027, 0.08), Color(0.62, 0.2, 0.14), Vector3(0, -0.2, 0))
	Kit.box(docs, Vector3(0.2, 0.012, 0.28), Vector3(0.36, 0.06, 0.09), paper, Vector3(0, -0.1, 0))
	Kit.box(docs, Vector3(0.2, 0.012, 0.28), Vector3(-0.3, 0.02, 0.1), paper, Vector3(0, 0.35, 0))
	# Lampião: ajuda a achar a mesa no canto escuro.
	Kit.cylinder(docs, 0.05, 0.07, 0.2, Vector3(0.7, 0.1, -0.15), Color.ORANGE).material_override = Kit.mat(Color(1.0, 0.7, 0.3), 3.0)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.7, 0.45, -0.05)
	lamp.light_color = Color(1.0, 0.75, 0.45)
	lamp.light_energy = 1.4
	lamp.omni_range = 4.5
	add_child(lamp)
	lamp.global_position = docs.to_global(lamp.position)


func _radio_station(pos: Vector3) -> void:
	var base := Kit.body(self, pos)
	Kit.solid_box(base, Vector3(1.4, 0.4, 1.4), Vector3(0, 0.2, 0), METAL)
	# Armário do rádio, com o painel virado para a entrada do acampamento.
	_cabinet = Kit.body(self, pos + Vector3(0, 0, 1.05))
	Kit.solid_box(_cabinet, Vector3(1.2, 1.5, 0.6), Vector3(0, 0.75, 0), CANVAS.darkened(0.25))
	Kit.box(_cabinet, Vector3(1.0, 0.5, 0.04), Vector3(0, 1.15, 0.31), Color(0.12, 0.13, 0.14))
	for i in 5:
		var tint := Color(0.3, 1.0, 0.4) if i % 2 == 0 else Color(1.0, 0.6, 0.15)
		Kit.box(_cabinet, Vector3(0.06, 0.06, 0.03), Vector3(-0.36 + i * 0.18, 1.28, 0.335), tint).material_override = Kit.mat(tint, 2.5)
	Kit.box(_cabinet, Vector3(0.7, 0.14, 0.03), Vector3(0, 1.05, 0.335), Color(0.35, 0.38, 0.36))
	radio_point = pos + Vector3(0, 0.6, 1.4)

	# A torre é um corpo à parte, para poder cair.
	_mast = Kit.body(self, pos + Vector3(0, 0.4, 0))
	Kit.solid_box(_mast, Vector3(0.25, 13.0, 0.25), Vector3(0, 6.3, 0), METAL)
	for i in 5:
		Kit.box(_mast, Vector3(1.5 - i * 0.2, 0.08, 0.08), Vector3(0, 4.6 + i * 1.7, 0), METAL)
	Kit.box(_mast, Vector3.ONE * 0.3, Vector3(0, 12.9, 0), Color.RED).material_override = Kit.mat(Color(1, 0.1, 0.1), 3.0)


# --- Construções do deserto ----------------------------------------------------

## Galpão aberto: só pilares e telhado.
func _shelter(pos: Vector3, yaw: float, w: float, d: float) -> void:
	var b := Kit.body(self, pos, yaw)
	for x: float in [-w / 2.0, 0.0, w / 2.0]:
		for z: float in [-d / 2.0, d / 2.0]:
			Kit.solid_box(b, Vector3(0.28, 3.4, 0.28), Vector3(x, 1.7, z), METAL)
	Kit.solid_box(b, Vector3(w + 0.9, 0.18, d + 0.9), Vector3(0, 3.5, 0), Color(0.5, 0.42, 0.34), Vector3(0.05, 0, 0))
	for i in 5:
		Kit.box(b, Vector3(0.12, 0.12, d + 0.8), Vector3(lerpf(-w * 0.45, w * 0.45, i / 4.0), 3.65, 0), METAL, Vector3(0.05, 0, 0))


func _drums(pos: Vector3) -> void:
	var b := Kit.body(self, pos, _rng.randf() * TAU)
	var spots := [Vector3(0, 0.45, 0), Vector3(0.68, 0.45, 0.1), Vector3(0.3, 0.45, 0.62)]
	for i in 3:
		Kit.cylinder(b, 0.3, 0.3, 0.9, spots[i], [Color(0.55, 0.2, 0.13), Color(0.27, 0.36, 0.3), Color(0.5, 0.4, 0.18)][i], Vector3.ZERO, 9)
		Kit.cylinder(b, 0.32, 0.32, 0.06, spots[i], METAL, Vector3.ZERO, 9)
	_hull(b, Vector3(1.3, 0.95, 1.2), Vector3(0.33, 0.47, 0.24))


func _fuel_tank(pos: Vector3) -> void:
	var b := Kit.body(self, pos)
	var white := Color(0.78, 0.74, 0.66)
	Kit.cylinder(b, 3.2, 3.2, 4.6, Vector3(0, 2.2, 0), white, Vector3.ZERO, 16)
	Kit.cylinder(b, 0.3, 3.3, 0.8, Vector3(0, 4.9, 0), white.darkened(0.12), Vector3.ZERO, 16)
	Kit.cylinder(b, 3.26, 3.26, 0.4, Vector3(0, 3.4, 0), Color(0.7, 0.24, 0.15), Vector3.ZERO, 16)
	for y in 8:
		Kit.box(b, Vector3(0.08, 0.06, 0.6), Vector3(-3.35, 0.5 + y * 0.52, 0), METAL)
	var s := CylinderShape3D.new()
	s.radius = 3.2
	s.height = 5.2
	Kit.collider(b, s, Vector3(0, 2.4, 0))


func _water_tower(pos: Vector3) -> void:
	var b := Kit.body(self, pos)
	for x: float in [-1.1, 1.1]:
		for z: float in [-1.1, 1.1]:
			Kit.solid_box(b, Vector3(0.2, 5.0, 0.2), Vector3(x, 2.5, z), WOOD)
	Kit.box(b, Vector3(2.9, 0.18, 2.9), Vector3(0, 5.05, 0), WOOD)
	Kit.cylinder(b, 1.4, 1.4, 2.1, Vector3(0, 6.2, 0), Color(0.5, 0.42, 0.34), Vector3.ZERO, 12)
	Kit.cylinder(b, 0.1, 1.6, 0.7, Vector3(0, 7.6, 0), METAL, Vector3.ZERO, 12)
	_hull(b, Vector3(2.8, 3.0, 2.8), Vector3(0, 6.4, 0))


func _well(pos: Vector3) -> void:
	var b := Kit.body(self, pos, 0.4)
	Kit.cylinder(b, 1.15, 1.25, 1.0, Vector3(0, 0.45, 0), STONE, Vector3.ZERO, 10)
	Kit.cylinder(b, 0.85, 0.85, 0.05, Vector3(0, 0.96, 0), Color(0.1, 0.14, 0.15), Vector3.ZERO, 10)
	for x: float in [-1.0, 1.0]:
		Kit.box(b, Vector3(0.16, 2.3, 0.16), Vector3(x, 1.4, 0), WOOD)
	Kit.box(b, Vector3(2.4, 0.16, 0.16), Vector3(0, 2.3, 0), WOOD)
	for s: float in [-1.0, 1.0]:
		Kit.box(b, Vector3(2.7, 0.08, 1.1), Vector3(0, 2.6, s * 0.45), WOOD.lightened(0.08), Vector3(s * 0.5, 0, 0))
	var c := CylinderShape3D.new()
	c.radius = 1.2
	c.height = 1.1
	Kit.collider(b, c, Vector3(0, 0.45, 0))


func _stall(pos: Vector3, yaw: float, cloth: Color) -> void:
	var b := Kit.body(self, pos, yaw)
	for x: float in [-1.4, 1.4]:
		for z: float in [-0.9, 0.9]:
			Kit.box(b, Vector3(0.1, 2.3 + z * 0.25, 0.1), Vector3(x, 1.15 + z * 0.12, z), WOOD)
	for i in 5:
		Kit.box(b, Vector3(0.64, 0.06, 2.4), Vector3(-1.28 + i * 0.64, 2.32, 0),
			cloth if i % 2 == 0 else Color(0.85, 0.78, 0.64), Vector3(-0.14, 0, 0))
	Kit.solid_box(b, Vector3(2.6, 0.9, 0.7), Vector3(0, 0.45, 0.4), WOOD.lightened(0.1))
	for i in 3:
		Kit.box(b, Vector3(0.5, 0.25, 0.45), Vector3(-0.8 + i * 0.8, 1.0, 0.4), [CLAY, BAG, WOOD][i])


## O tronco curvo tem três partes; as folhas saem do topo e caem.
func _palm(pos: Vector3) -> void:
	var b := Kit.body(self, pos, _rng.randf() * TAU)
	var h := _rng.randf_range(4.2, 6.2)
	var lean := _rng.randf_range(0.04, 0.16)
	var foot := Vector3(0, -0.2, 0)
	for i in 3:
		var up := Basis(Vector3.RIGHT, lean * (i + 0.5)) * Vector3(0, h / 3.0, 0)
		Kit.cylinder(b, 0.15 - i * 0.02, 0.2 - i * 0.02, h / 3.0 + 0.08, foot + up / 2.0, WOOD.lightened(0.06 * i), Vector3(lean * (i + 0.5), 0, 0), 6)
		foot += up
	var leaves := Kit.colored_batch(Kit.box_mesh(Vector3.ONE), 16)
	for i in 8:
		var turn := Basis(Vector3.UP, TAU * i / 8.0 + _rng.randf() * 0.3)
		var green := PALM.lightened(_rng.randf() * 0.12)
		for k in 2:
			var drop := -0.12 - k * 0.6
			var rot := turn * Basis(Vector3.RIGHT, -drop)
			var out := turn * Vector3(0, -0.05 - k * 0.42, 0.7 + k * 1.15)
			var size := Vector3(0.5 - k * 0.16, 0.05, 1.35)
			leaves.multimesh.set_instance_transform(i * 2 + k, Transform3D(rot.scaled_local(size), foot + out))
			leaves.multimesh.set_instance_color(i * 2 + k, green.darkened(k * 0.08))
	b.add_child(leaves)
	var s := CylinderShape3D.new()
	s.radius = 0.22
	s.height = h
	Kit.collider(b, s, Vector3(0, h / 2.0, h * lean * 0.4))
