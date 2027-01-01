class_name JungleWorld
extends World
## Selva: o rio liga a base ao sul às ruínas a noroeste, passando pela cachoeira e pela ponte.

const River := preload("res://scripts/jungle_river.gd")
const GRASS := Color("27553a")
const MOSS := Color("758837")
const MUD := Color("674432")
const WATER := River.WATER
const ROCK := Color("485451")

const BASE := Vector2(-22, 186)
const PAD := Vector2(-22, 178)
## Entradas das barracas, em relação à base.
const TENTS: Array[Vector2] = [Vector2(-12.9, 4), Vector2(-12.9, 11), Vector2(13.9, 10)]
const PICKUP := Vector2(-136, -118)
## Corredores de aproximação sem copas, com espaço para as pás nas curvas.
const APPROACHES := [
	[PAD, Vector2(-23, 125)],
	[Vector2(-23, 139), Vector2(41, 109)],
	[Vector2(-23, 125), Vector2(-89, 66)],
	[Vector2(-112, 63), Vector2(-112, 125)],
	[River.BRIDGE, PICKUP],
]
## Cada local: centro e a posição das defesas em relação a ele.
const SITES: Array[Dictionary] = [
	{"label": "Radar do depósito", "center": Vector2(-112, 44), "lift": 9.0,
		"flaks": [Vector2(12, 9)], "sams": []},
	{"label": "Radar da cachoeira", "center": Vector2(112, -24), "lift": 14.0,
		"flaks": [Vector2(-13, 8)], "sams": [Vector2(11, 7)]},
	{"label": "Radar da serra", "center": Vector2(44, -146), "lift": 23.0,
		"flaks": [Vector2(-14, 9), Vector2(15, -3)], "sams": [Vector2(2, 13)]},
]
const RADAR_OFFSET := Vector2(0, -8)
const SITE_RADIUS := 25.0

## Áreas aplainadas: {center, radius, height, clear}
var _pads: Array[Dictionary] = []


func _configure() -> void:
	half = 260.0
	limit = 222.0
	step = 4.0
	nav_cell = 0.8
	view_distance = 800.0
	player_spawn = Vector3(-16, 0, 194)
	dirt = MUD
	sea_level = WATER
	_noise.seed = 23
	_noise.frequency = 0.0075
	_noise.fractal_octaves = 3
	sky_top = Color("2674ae")
	sky_horizon = Color("f7ebd2")
	ambient = Color("789dba")
	fog = Color("87afbf")
	fog_density = 0.00085
	sun_color = Color("ffe4b3")
	sun_angle = Vector3(-34, 48, 0)
	shadow_distance = 188.0
	mountains = Color("215259")
	_pad(BASE, 25.0, 1.0, 5.0)
	_pad(PICKUP, 24.0, 2.0, 5.0)
	for s in SITES:
		_pad(s.center, SITE_RADIUS, s.lift, 17.0)


## `clear` é a faixa em volta sem árvores altas, para o local ser visto do alto.
func _pad(center: Vector2, radius: float, lift: float, clear: float) -> void:
	_pads.append({"clear": clear, "center": center, "radius": radius, "height": maxf(_hills(center.x, center.y), 2.0) + lift})


func _hills(x: float, z: float) -> float:
	return _noise.get_noise_2d(x, z) * 24.0 + 6.0


## Duas serras contínuas escondem o fim do terreno mesmo no teto de voo.
func _build_horizon() -> void:
	const SIDES := 180
	for layer in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in SIDES:
			var dir := Vector2.from_angle(TAU * i / SIDES)
			var noise := _noise.get_noise_2d(dir.x * 390, dir.y * 390 + layer * 1700)
			var h := 37.0 + 42.0 * layer + noise * 62.0 + 3.0 * sin(i * 17.0)
			var radius := 360.0 + layer * 117.0 - noise * 32.0
			var slope := 0.4 + 0.28 * sin(i * 0.67 + layer)
			for section: Vector2 in [Vector2(radius - 86, -35), Vector2(radius - 36, h * slope), Vector2(radius + 25, h)]:
				st.add_vertex(Vector3(dir.x * section.x, section.y, dir.y * section.x))
		for i in SIDES:
			var a := i * 3
			var b := (i + 1) % SIDES * 3
			for k in 2:
				for j: int in [a, a + 1, b, b, a + 1, b + 1]:
					st.add_index(j + k)
		st.deindex()
		st.generate_normals()
		var ridge := Kit.mesh(self, st.commit(), Vector3.ZERO, Kit.mat(mountains.lightened(layer * 0.22)))
		ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func river_x(z: float) -> float:
	return sin(z * 0.014) * 55.0 + sin(z * 0.033 + 1.0) * 14.0


func height(x: float, z: float) -> float:
	var d := absf(x - river_x(z))
	var point := Vector2(x, z)
	var h := maxf(_hills(x, z), WATER + 1.6)
	# A serra continua além da plataforma do radar norte.
	h += 13.0 * (1.0 - smoothstep(12.0, 61.0, point.distance_to(SITES[2].center)))
	h = River.carve(point, d, h)
	for p in _pads:
		var away := point.distance_to(p.center)
		if away < p.radius * 1.8:
			h = lerpf(p.height, h, smoothstep(p.radius, p.radius * 1.8, away))
	var edge := maxf(absf(x), absf(z))
	return h + smoothstep(limit - 2.0, half - 4.0, edge) * (20.0 + _noise.get_noise_2d(x * 3.0, z * 3.0) * 18.0) * smoothstep(8.0, 60.0, d)


## A ponte e o paredão são mais altos que o leito. Antecipar a subida mantém
## o voo assistido livre sem erguer o terreno por onde passa a lancha.
func chopper_height(x: float, z: float) -> float:
	var h := height(x, z)
	var point := Vector2(x, z)
	var bridge := (point - River.BRIDGE).abs()
	if bridge.x < 33.0 and bridge.y < 16.0:
		var weight := 1.0 - smoothstep(8.0, 16.0, bridge.y)
		return lerpf(h, maxf(h, River.DECK + 4.8), weight)
	var falls := point - River.FALLS
	if absf(falls.x) < 30.0 and falls.y > -30.0 and falls.y < 32.0:
		# Na lateral, dá para seguir a curva do rio sem subir até o topo.
		var front := falls.y + maxf(absf(falls.x) - 13.0, 0.0) * 0.8
		return lerpf(h, maxf(h, River.CREST + 6.0), 1.0 - smoothstep(15.0, 32.0, front))
	return h


func radar_at(i: int) -> Vector2:
	return SITES[i].center + RADAR_OFFSET


func _tint(normal: Vector3, center: Vector3) -> Color:
	var point := Vector2(center.x, center.z)
	if River.on_road(point):
		return Color("997354")
	var depot: Vector2 = point - SITES[0].center
	if depot.y > 8.0 and depot.y < 74.0 and absf(depot.x) < 3.6:
		return Color("a4794e")
	if center.y < WATER + 0.9:
		return Color("b08b5f")
	if normal.y < 0.76:
		return ROCK.lerp(GRASS, clampf(normal.y - 0.32, 0, 0.45))
	for p in _pads:
		var away := point.distance_to(p.center)
		if away < p.radius * 0.8 + _noise.get_noise_2d(center.x * 8.0, center.z * 8.0) * 9.0:
			return MUD.lerp(Color("bd9058"), 0.36 + 0.12 * sin(away))
	var moss := clampf(_noise.get_noise_2d(center.x * 3.0 + 300.0, center.z * 3.0) * 1.6 + 0.4, 0.0, 1.0)
	return MUD.lerp(GRASS.lerp(MOSS, moss), clampf(normal.y * 7.0 - 5.2, 0.0, 1.0))


func _build() -> void:
	var river := River.new()
	add_child(river)
	river.build(half, not weather.is_empty())
	_wind_materials.append(river.water)
	_build_base()
	for i in SITES.size():
		_build_site(i)
	_build_pickup()
	_build_jungle()
	_grass(PAD, 8.3, GRASS)
	_grass(PICKUP, 9.5, MOSS)


func _build_base() -> void:
	# Pista de pouso com o H
	var p := ground(PAD.x, PAD.y)
	if not weather.is_empty():
		Night.light(self, p + Vector3(0, 5, 5), ACCENT, 14.0, 5.0)
		Night.light(self, p + Vector3(-10, 4, -4), Color("ffbe75"), 16.0, 4.0)
	var deck := Kit.body(self, p)
	Kit.cylinder(deck, 7.5, 7.9, 0.16, Vector3(0, 0.04, 0), Color("353c40"), Vector3.ZERO, 32)
	var s := CylinderShape3D.new()
	s.radius = 7.6
	s.height = 0.16
	Kit.collider(deck, s, Vector3(0, 0.04, 0))
	var white := Color("f5f2d9")
	var ring := Kit.colored_batch(Kit.box_mesh(Vector3.ONE), 64)
	for i in 32:
		var turn := Basis(Vector3.UP, TAU * i / 32.0)
		ring.multimesh.set_instance_transform(i, Transform3D(turn.scaled_local(Vector3(1.12, 0.02, 0.25)), turn * Vector3(0, 0.14, 5.5)))
		ring.multimesh.set_instance_color(i, white)
		ring.multimesh.set_instance_transform(32 + i, Transform3D(turn.scaled_local(Vector3(0.88, 0.02, 0.42)), turn * Vector3(0, 0.14, 6.58)))
		ring.multimesh.set_instance_color(32 + i, ACCENT)
	deck.add_child(ring)
	for x: float in [-1.3, 1.3]:
		Kit.box(deck, Vector3(0.75, 0.02, 4.9), Vector3(x, 0.14, 0), white)
	Kit.box(deck, Vector3(1.85, 0.02, 0.75), Vector3(0, 0.14, 0), white)
	for i in 8:
		var a := TAU * i / 8.0
		var lamp := Kit.box(deck, Vector3(0.22, 0.16, 0.22), Vector3(cos(a) * 7.1, 0.2, sin(a) * 7.1), ACCENT)
		lamp.material_override = Kit.mat(ACCENT, 1.6)
	var at := func(x: float, z: float) -> Vector3: return ground(BASE.x + x, BASE.y + z)
	_tent(at.call(-16, 4), PI / 2.0)
	_tent(at.call(-16, 11), PI / 2.0)
	_tent(at.call(17, 10), -PI / 2.0)
	_truck(at.call(16, -3), 2.6)
	_container(at.call(-15, -8), 0.35, Color(0.33, 0.4, 0.29))
	_crates(at.call(12, 5), 4)
	_crates(at.call(-8, 15), 3)
	_ammo_crate(at.call(9, 13))
	_sandbags(at.call(-13, -19), 0.45, 6.0)
	_sandbags(at.call(13, -19), -0.45, 6.0)
	_windsock(at.call(-10, -14))
	_control_tower(at.call(15, -13))
	for side: float in [-1, 1]:
		for i in 3:
			var at_light: Vector3 = at.call(side * 6, -17 - i * 3)
			Kit.box(self, Vector3(0.65, 0.2, 0.65), at_light + Vector3.UP * 0.08, METAL)
			Night.beacon(self, at_light + Vector3.UP * 0.24, ACCENT)
	# Tambores de combustível
	var fuel := Kit.body(self, at.call(15, 3))
	for i in 5:
		var o := Vector3((i % 3) * 0.75, 0.5, (i / 3) * 0.75)
		Kit.cylinder(fuel, 0.32, 0.32, 1.0, o, Color(0.55, 0.2, 0.13) if i % 2 == 0 else Color(0.3, 0.36, 0.26), Vector3.ZERO, 9)
	var pile := BoxShape3D.new()
	pile.size = Vector3(2.2, 1.0, 1.4)
	Kit.collider(fuel, pile, Vector3(0.75, 0.5, 0.35))


func _windsock(p: Vector3) -> void:
	var b := Kit.body(self, p)
	Kit.solid_box(b, Vector3(0.9, 0.6, 0.9), Vector3.UP * 0.3, ROCK)
	Kit.solid_box(b, Vector3(0.14, 7, 0.14), Vector3.UP * 3.5, METAL)
	Night.beacon(b, Vector3.UP * 7.1, ACCENT)
	var origin := Vector3.UP * 6.5
	var length := 0.72
	for i in 5:
		var rot := Vector3(0, -0.48, -1.65 - 0.1 * i)
		var axis := Basis.from_euler(rot).y * length
		var tint := Color("e64019") if i % 2 == 0 else Color("fff2da")
		Kit.cylinder(b, 0.5 - i * 0.05, 0.55 - i * 0.05, length + 0.04, origin + axis * 0.5, tint, rot)
		origin += axis


func _control_tower(p: Vector3) -> void:
	var b := Kit.body(self, p, -0.28)
	for x: float in [-1.65, 1.65]:
		for z: float in [-1.65, 1.65]:
			Kit.solid_box(b, Vector3(0.32, 5, 0.32), Vector3(x, 2.5, z), METAL)
		Kit.box(b, Vector3(0.2, 0.2, 5.7), Vector3(x, 2.4, 0), METAL, Vector3(0.94, 0, 0))
	Kit.solid_box(b, Vector3(4.8, 1.2, 4.8), Vector3(0, 5.4, 0), CANVAS)
	Kit.box(b, Vector3(4.9, 0.22, 4.9), Vector3(0, 5.65, 0), ACCENT)
	Kit.solid_box(b, Vector3(4.35, 1.6, 4.35), Vector3(0, 6.8, 0), Color("183545"))
	for i in 4:
		var yaw := i * PI / 2.0
		for x: float in [-2.1, 0.0]:
			Kit.box(b, Vector3(0.16, 1.7, 0.16), Vector3(x, 6.8, 2.15).rotated(Vector3.UP, yaw), METAL)
	Kit.solid_box(b, Vector3(5.4, 0.35, 5.4), Vector3(0, 7.76, 0), METAL)
	Kit.box(b, Vector3(0.12, 3.6, 0.12), Vector3(1.6, 9.6, -1.5), METAL)
	Night.beacon(b, Vector3(1.6, 11.45, -1.5), Color("ff4828"))
	if not weather.is_empty():
		var lamp := Vector3(-2.4, 5.8, 1.6)
		Night.beacon(b, lamp, Color("c8edff"))
		Night.light(b, lamp, Color("b4e4ff"), 18.0, 7.0)


func _build_site(index: int) -> void:
	var site := SITES[index]
	var c: Vector2 = site.center
	var at := func(o: Vector2) -> Vector3: return ground(c.x + o.x, c.y + o.y)
	var radar: Vector3 = at.call(RADAR_OFFSET)
	# Fundação rente ao chão e quatro cantos pintados. O centro fica livre para a queda da antena.
	Kit.cylinder(self, 4.3, 4.5, 0.14, radar - Vector3.UP * 0.04, ROCK, Vector3.ZERO, 8)
	for i in 4:
		var yaw := PI * i / 2
		Kit.box(self, Vector3(2.7, 0.03, 0.36), radar + Vector3(0, 0.05, 3.7).rotated(Vector3.UP, yaw),
			Color("e9a836"), Vector3(0, yaw, 0))
	if not weather.is_empty():
		Night.light(self, radar + Vector3(0, 5, 3), Color("ff8d4b"), 16.0, 5.0)
	for o: Vector2 in site.flaks:
		for i in 5:
			var a := i * TAU / 5.0 + 0.3
			var reach := 4.0
			if i == 2:
				# A de trás reforça a frente e deixa a passagem da guarnição.
				a = -0.33
				reach = 4.7
			_sandbags(at.call(o + Vector2(sin(a), cos(a)) * reach), a, 3.0)
	_crates(at.call(Vector2(-4, 4)), 4)
	_crates(at.call(Vector2(6, -12)), 3)
	_sandbags(at.call(Vector2(8, 19)), -0.2, 6.0)
	if index != 0:
		_sandbags(at.call(Vector2(-7, 19)), 0.2, 6.0)
	match index:
		0: # A estrada de serviço do depósito aponta para o radar.
			_container(at.call(Vector2(14, -14)), -0.5, Color("93512b"))
			_container(at.call(Vector2(16, -9)), -0.5, Color("465636"))
			_cistern(at.call(Vector2(-15, -10)), 5.8)
			_cistern(at.call(Vector2(-18, -2)), 4.2)
			_truck(at.call(Vector2(-8, 19)), 0.14)
			_tent(at.call(Vector2(-7, -17)), 0.5)
		1: # Casa de bombas voltada para a cachoeira.
			_pump_house(at.call(Vector2(-15, -12)))
			_tower(at.call(Vector2(13, -13)))
			_container(at.call(Vector2(8, -17)), 0.15, Color("316066"))
			_tent(at.call(Vector2(11, -6)), -0.8)
		2: # Casamatas recuadas deixam livres os arcos dos dois antiaéreos.
			_casemate(at.call(Vector2(-15, -9)), 0.72)
			_casemate(at.call(Vector2(10, -16)), -0.51)
			_tower(at.call(Vector2(-6, -19)))
			_truck(at.call(Vector2(-17, 0)), 2.7)


func _cistern(p: Vector3, h: float) -> void:
	var b := Kit.body(self, p)
	var tank := Kit.cylinder(b, 3.4, 3.4, h, Vector3.UP * h * 0.5, Color("c3b89d"), Vector3.ZERO, 16)
	Kit.collider(b, tank.mesh.create_convex_shape(), tank.position)
	for y: float in [0.24, h * 0.68, h - 0.24]:
		Kit.cylinder(b, 3.43, 3.43, 0.46, Vector3.UP * y, Color("a13720"), Vector3.ZERO, 16)
	Kit.cylinder(b, 0.8, 3.49, 0.62, Vector3.UP * (h + 0.3), METAL, Vector3.ZERO, 16)
	Kit.cylinder(b, 0.52, 0.52, 0.46, Vector3.UP * (h + 0.81), ROCK)
	for x: float in [-0.4, 0.4]:
		Kit.box(b, Vector3(0.09, h + 0.6, 0.1), Vector3(x, h * 0.5 + 0.3, 3.48), METAL)
	for i in int(h / 0.5):
		Kit.box(b, Vector3(0.8, 0.06, 0.1), Vector3(0, 0.45 + i * 0.5, 3.48), METAL)


func _pump_house(p: Vector3) -> void:
	var b := Kit.body(self, p)
	Kit.solid_box(b, Vector3(8, 4, 7), Vector3(0, 2, 0), Color("adb39d"))
	Kit.solid_box(b, Vector3(8.8, 0.4, 7.7), Vector3(0, 4.2, 0), Color("26515b"))
	Kit.box(b, Vector3(3, 2.9, 0.12), Vector3(-1.6, 1.45, 3.52), Color("334448"))
	for x: float in [1, 2, 3]:
		Kit.box(b, Vector3(0.8, 1.25, 0.12), Vector3(x, 2.4, 3.52), Color("1a434b"))
	# As tubulações entram no solo onde começa o declive até a cachoeira.
	var intake := Color("337075")
	for z: float in [-1.7, 1.7]:
		Kit.cylinder(b, 1.1, 1.1, 0.56, Vector3(0, 4.68, z), METAL)
		Kit.cylinder(b, 0.88, 0.88, 0.58, Vector3(0, 4.68, z), Color("252d33"))
		var rot := Vector3(0, 0, PI * 0.5)
		var pipe := Kit.cylinder(b, 0.74, 0.74, 9, Vector3(-8.5, 0.78, z), intake, rot)
		Kit.collider(b, pipe.mesh.create_convex_shape(), pipe.position, rot)
		var elbow := Vector3(-13, 0.78, z)
		var depth := maxf(1.0, p.y - height(p.x + elbow.x, p.z + z) + 2.0)
		Kit.mesh(b, Kit.sphere_mesh(0.74, 1.48, 8, 4), elbow, Kit.mat(intake))
		var inlet := Kit.cylinder(b, 0.74, 0.74, depth, elbow - Vector3.UP * depth * 0.5, intake)
		Kit.collider(b, inlet.mesh.create_convex_shape(), inlet.position)
		for i in 4:
			Kit.cylinder(b, 0.81, 0.81, 0.29, Vector3(-4.5 - 2.7 * i, 0.78, z), ACCENT, rot)


func _casemate(p: Vector3, yaw: float) -> void:
	var b := Kit.body(self, p, yaw)
	Kit.solid_box(b, Vector3(8.6, 3.3, 5.5), Vector3(0, 1.65, 0), Color("777565"))
	Kit.solid_box(b, Vector3(9.6, 0.65, 6.6), Vector3(0, 3.56, 0), ROCK)
	Kit.box(b, Vector3(6.6, 0.54, 0.08), Vector3(0, 2.3, 2.76), Color("181e21"))
	for x: float in [-3.7, 3.7]:
		Kit.solid_box(b, Vector3(1, 2.6, 1.6), Vector3(x, 1.3, 3), ROCK)
		Kit.box(b, Vector3(1.04, 0.48, 1.64), Vector3(x, 2.12, 3), Color("b83825"))
		Night.beacon(b, Vector3(x, 3.96, 2.9), Color("ff4525"))


## Ruína de pedra onde a equipe se protege.
func _build_pickup() -> void:
	var at := func(x: float, z: float) -> Vector3: return ground(PICKUP.x + x, PICKUP.y + z)
	# Faixas rente ao chão, sem colisão no trajeto dos soldados até as portas.
	var center: Vector3 = at.call(0, 0)
	var signal_color := Color("54ff98")
	var paint := Kit.mat(signal_color, 1.4 if not weather.is_empty() else 0.18)
	if not weather.is_empty():
		# A luz da clareira recorta a fuselagem e os soldados na chuva.
		Night.light(self, center + Vector3(3, 7, 4), Color("b2ffe1"), 16.0, 6.0)
	for i in 4:
		var yaw := PI * i / 2.0
		var rot := Vector3(0, yaw, 0)
		for size: Vector3 in [Vector3(3.6, 0.04, 0.58), Vector3(0.58, 0.04, 3.6)]:
			var p := Vector3(6, 0.04, 6) - 0.5 * size
			Kit.mesh(self, Kit.box_mesh(size), center + p.rotated(Vector3.UP, yaw), paint, rot)
		if not weather.is_empty():
			var light := center + Vector3(7, 0.16, 7).rotated(Vector3.UP, yaw)
			Night.beacon(self, light, signal_color)
			Night.light(self, light + Vector3.UP, signal_color, 6.0, 1.8)
	_gateway(at.call(-5, -19))
	_wall_ruin(at.call(-11, -8), 0.7)
	_wall_ruin(at.call(-14, 3), PI / 2.0)
	_wall_ruin(at.call(-7, -14), 0.1)
	_sandbags(at.call(-10, 10), 2.4, 5.0)
	_crates(at.call(-12, -3), 3)
	Kit.rock(self, at.call(12, -13), Vector3(2.4, 1.8, 2.1), STONE.darkened(0.25), _rng)
	Kit.rock(self, at.call(15, 9), Vector3(1.8, 1.5, 2.2), STONE.darkened(0.3), _rng)


## O pórtico fica na borda norte, fora da área de embarque.
func _gateway(p: Vector3) -> void:
	var b := Kit.body(self, p, 0.29)
	var stone := Color("807660")
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(s * 3.6, 0, 0)
		Kit.solid_box(b, Vector3(3.8, 1.4, 3.8), foot + Vector3.UP * 0.5, ROCK)
		Kit.solid_box(b, Vector3(2.6, 5.6, 2.6), foot + Vector3.UP * 3.9, stone)
		for y: float in [1.55, 5.8, 6.5]:
			Kit.box(b, Vector3(3.15, 0.42, 3.15), foot + Vector3.UP * y, ROCK)
		Kit.box(b, Vector3(1.55, 3.3, 0.16), foot + Vector3(0, 3.7, 1.32), ROCK)
		Kit.box(b, Vector3(0.91, 0.91, 0.24), foot + Vector3(0, 3.7, 1.4), stone, Vector3(0, 0, PI / 4))
		var side := Vector3(s * 8.0, 0, 1.5)
		for i in (4 if s > 0 else 2):
			Kit.solid_box(b, Vector3(2.4, 1.2, 2.4), side + Vector3.UP * (0.5 + 1.2 * i), stone, Vector3(0, 0.13 * i, 0))
	Kit.solid_box(b, Vector3(12.5, 1.3, 3.7), Vector3.UP * 7.3, ROCK)
	Kit.solid_box(b, Vector3(10.6, 0.8, 3.2), Vector3.UP * 8.3, stone)
	Kit.solid_box(b, Vector3(6.2, 0.7, 2.8), Vector3.UP * 9.0, ROCK)
	for i in 13:
		var x := i - 6.0
		var y := 8.0 if absf(x) > 5 else (8.7 if absf(x) > 3 else 9.4)
		var green := GRASS.lerp(MOSS, _rng.randf())
		var mat := Kit.mat(green)
		Kit.mesh(b, Kit.sphere_mesh(1.3, 1.4, 6, 3), Vector3(x, y, _rng.randf_range(0.95, 1.4)), mat)
		var length := _rng.randf_range(1.2, 4.2)
		Kit.cylinder(b, 0.28, 0.05, length, Vector3(x, y - length / 2, 1.94), green, Vector3.ZERO, 5)


func _define_enemies() -> void:
	for s in SITES:
		var c: Vector2 = s.center
		_soldier(c + Vector2(-9, 13), [c + Vector2(-14, 12), c + Vector2(4, 14)])
		_soldier(c + Vector2(15, 2), [c + Vector2(17, -8), c + Vector2(17, 13)])
		_soldier(c + Vector2(-8, -4), [c + Vector2(-12, -2), c + Vector2(6, -3)])
		_soldier(c + Vector2(0, 17), [], Enemy.Kind.ROCKET)


func _soldier(at: Vector2, route: Array, kind := Enemy.Kind.SOLDIER) -> void:
	enemy_spawns.append({"pos": ground(at.x, at.y, 0.1), "tower": false, "kind": kind,
		"route": route.map(func(p: Vector2) -> Vector3: return ground(p.x, p.y))})


# --- Vegetação ---------------------------------------------------------------

## Milhares de árvores desenhadas em blocos: cada bloco é um desenho só por tipo de árvore.
func _build_jungle() -> void:
	const CELL := 8.6
	const SCALES: Array[float] = [0.82, 1.0, 1.2]
	# A vegetação e as linhas de visão não mudam ao acrescentar caixas e construções.
	_rng.seed = 42
	var kinds := [_broad_tree(), _tall_tree(), _palm()]
	var plant := _fern()
	var blocks := {}
	var trees: Array[Dictionary] = []
	var n := int(half / CELL)
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			var p := Vector2(ix, iz) * CELL + Vector2(_rng.randf_range(-3.2, 3.2), _rng.randf_range(-3.2, 3.2))
			for k in 2:
				var q := p + Vector2(_rng.randf_range(-4, 4), _rng.randf_range(-4, 4))
				if not _is_free(q, -4.0, false):
					continue
				var base := ground(q.x, q.y)
				if base.y > WATER + 0.5:
					var tilt := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 1.5))
					_plant(blocks, q, 3, Transform3D(tilt, base))
			if not _is_free(p, 5.0, true):
				continue
			var at := ground(p.x, p.y, -0.3)
			if at.y < WATER + 0.3:
				continue
			var bank := absf(p.x - river_x(p.y))
			var roll := _rng.randf()
			var kind := 0 if roll < 0.64 else (1 if roll < 0.87 else 2)
			if bank < 27.0 or at.y < WATER + 2.5:
				kind = 2 # palmeiras na margem do rio
			var size := _rng.randi() % 3
			var turned := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * SCALES[size])
			_plant(blocks, p, kind, Transform3D(turned, at))
			if maxf(absf(p.x), absf(p.y)) < limit + 8.0:
				trees.append({"at": at, "kind": kind, "scale": SCALES[size], "size": size})
	for key: Vector3i in blocks:
		var low := key.z == 3
		_draw_block(plant if low else kinds[key.z].mesh, blocks[key], low)
	_collide_trees(trees, kinds, SCALES)


func _is_free(p: Vector2, margin: float, tall: bool) -> bool:
	if absf(p.x) > half - 2.0 or absf(p.y) > half - 2.0 or absf(p.x - river_x(p.y)) < 15.0 + margin:
		return false
	if River.clear_bank(p):
		return false
	for pad in _pads:
		if p.distance_to(pad.center) < pad.radius + (pad.clear if tall else margin):
			return false
	if tall:
		for lane: Array in APPROACHES:
			var q := Geometry2D.get_closest_point_to_segment(p, lane[0], lane[1])
			if p.distance_squared_to(q) < 13.0 * 13.0:
				return false
	return true


func _plant(blocks: Dictionary, p: Vector2, kind: int, at: Transform3D) -> void:
	const BLOCK := 65.0
	var key := Vector3i(floori(p.x / BLOCK), floori(p.y / BLOCK), kind)
	if not blocks.has(key):
		blocks[key] = []
	blocks[key].append(at)


func _draw_block(shape: Mesh, places: Array, low: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = shape
	mm.instance_count = places.size()
	var center: Vector3 = places[0].origin
	for i in places.size():
		var at: Transform3D = places[i]
		# Manchas de floresta úmida e clareiras quentes em vez de sortear cada copa isoladamente.
		var wet := _noise.get_noise_2d(at.origin.x * 2.6, at.origin.z * 2.6)
		var leaf := Color("105343").lerp(Color("94af2c"), clampf(wet * 0.84 + _rng.randf_range(0.1, 0.65), 0.0, 1.0))
		if low:
			leaf = leaf.lightened(0.09)
		at.origin -= center
		mm.set_instance_transform(i, at)
		mm.set_instance_color(i, leaf.darkened(_rng.randf() * 0.16))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.extra_cull_margin = 1.5
	mi.position = center
	if low:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 150.0
	add_child(mi)


## Troncos param tudo; copas tapam a visão e param tiros e helicópteros.
func _collide_trees(trees: Array[Dictionary], kinds: Array, scales: Array[float]) -> void:
	var shapes := []
	for kind: Dictionary in kinds:
		var row := []
		for s in scales:
			var trunk := CylinderShape3D.new()
			trunk.radius = kind.trunk * s
			trunk.height = kind.height * s
			var crown := SphereShape3D.new()
			crown.radius = kind.radius * s
			row.append([trunk, crown])
		shapes.append(row)
	const BLOCK := 90.0
	var bodies := {}
	for t in trees:
		var key := Vector2i(floori(t.at.x / BLOCK), floori(t.at.z / BLOCK))
		if not bodies.has(key):
			var trunks := StaticBody3D.new()
			trunks.collision_layer = Game.LAYER_WORLD | Game.LAYER_SOLID
			var crowns := StaticBody3D.new()
			crowns.collision_layer = Game.LAYER_CANOPY
			bodies[key] = [trunks, crowns]
		var kind: Dictionary = kinds[t.kind]
		var pair: Array = shapes[t.kind][t.size]
		_tree_shape(bodies[key][0], pair[0], t.at + Vector3(0, kind.height * t.scale / 2.0, 0))
		_tree_shape(bodies[key][1], pair[1], t.at + Vector3(0, kind.crown * t.scale, 0))
	# Entram na cena já completos: montar com o corpo ativo seria bem mais lento.
	for pair: Array in bodies.values():
		add_child(pair[0])
		add_child(pair[1])


## As árvores da selva são fixas. O próprio bloco pode manter as formas
## de colisão sem precisar de dois nós CollisionShape3D para cada árvore.
func _tree_shape(body: StaticBody3D, shape: Shape3D, pos: Vector3) -> void:
	var id := body.create_shape_owner(body)
	body.shape_owner_set_transform(id, Transform3D(Basis.IDENTITY, pos))
	body.shape_owner_add_shape(id, shape)


func _tree_mesh(trunk: Array, leaves: Array) -> ArrayMesh:
	var bark := Kit.mat(Color("473428"))
	var leaf := _leaf_material()
	var out := ArrayMesh.new()
	for part: Array in [[trunk, bark], [leaves, leaf]]:
		if part[0].is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for piece: Array in part[0]:
			st.append_from(piece[0], 0, piece[1])
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, part[1])
	return out


func _stem(r_top: float, r_bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bottom
	c.height = h
	c.radial_segments = 6
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	return c


func _ball(at: Vector3, r: float, squash: float) -> Array:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 * squash
	s.radial_segments = 7
	s.rings = 3
	return [s, Transform3D(Basis(Vector3.UP, at.x + at.z), at)]


func _broad_tree() -> Dictionary:
	var shape := _tree_mesh(
		[[_stem(0.24, 0.52, 9.2), Transform3D(Basis(), Vector3(0, 3.8, 0))]],
		[_ball(Vector3(0, 9.8, 0), 3.9, 0.74), _ball(Vector3(2.3, 7.6, 1.2), 2.9, 0.66), _ball(Vector3(-2.1, 8.0, -1.3), 3.3, 0.7)])
	return {"mesh": shape, "trunk": 0.4, "height": 8.0, "crown": 8.9, "radius": 3.5}


func _tall_tree() -> Dictionary:
	var shape := _tree_mesh(
		[[_stem(0.3, 0.72, 15.5), Transform3D(Basis(), Vector3(0, 6.9, 0))]],
		[_ball(Vector3(0, 15.0, 0), 5.4, 0.46), _ball(Vector3(1.4, 16.4, -0.8), 3.6, 0.5), _ball(Vector3(-2.6, 12.5, 1.8), 3.3, 0.63)])
	return {"mesh": shape, "trunk": 0.55, "height": 14.5, "crown": 15.0, "radius": 3.6}


func _palm() -> Dictionary:
	var leaves := []
	var blade := PrismMesh.new()
	blade.size = Vector3(1.05, 2.1, 0.09)
	for i in 9:
		var turn := Basis(Vector3.UP, TAU * i / 9.0 + (i % 2) * 0.18)
		var up := Vector3(0, 0.25 + (i % 3) * 0.37, -1.8)
		var down := Vector3(0, -1.6 + (i % 3) * 0.35, -1.45)
		var start := Vector3.UP * 9.1
		# Duas pontas unidas pela parte larga da folha.
		for v: Vector3 in [-up, down]:
			var tilt := Basis(Vector3.RIGHT, atan2(v.z, v.y)).scaled_local(Vector3(1, v.length() / 2.1, 1))
			leaves.append([blade, Transform3D(turn * tilt, turn * (start + up + v * 0.5))])
	var shape := _tree_mesh([[_stem(0.16, 0.32, 10.0), Transform3D(Basis(), Vector3(0, 4.2, 0))]], leaves)
	return {"mesh": shape, "trunk": 0.28, "height": 9.2, "crown": 9.0, "radius": 1.9}


## Folhagem baixa: só enfeite.
func _fern() -> ArrayMesh:
	var leaves := []
	var blade := PrismMesh.new()
	blade.size = Vector3(0.57, 1.72, 0.06)
	for i in 9:
		var turn := Basis(Vector3.UP, TAU * i / 9.0)
		var tilt := turn * Basis(Vector3.RIGHT, -1.18 + 0.35 * (i % 3))
		leaves.append([blade, Transform3D(tilt, tilt.y * 0.74 - Vector3.UP * 0.06)])
	return _tree_mesh([], leaves)
