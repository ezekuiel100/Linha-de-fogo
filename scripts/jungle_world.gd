class_name JungleWorld
extends World
## Selva: base aliada ao sul, um rio cortando o mapa, três radares nos morros e a equipe a noroeste.

const GRASS := Color(0.24, 0.4, 0.17)
const MOSS := Color(0.36, 0.45, 0.2)
const MUD := Color(0.38, 0.28, 0.18)
const WATER := -5.0

const BASE := Vector2(-22, 186)
const PAD := Vector2(-22, 178)
## Entradas das barracas, em relação à base.
const TENTS: Array[Vector2] = [Vector2(-12.9, 4), Vector2(-12.9, 11), Vector2(13.9, 10)]
const PICKUP := Vector2(-136, -118)
## Cada local: centro e a posição das defesas em relação a ele.
const SITES: Array[Dictionary] = [
	{"center": Vector2(-112, 44), "flaks": [Vector2(12, 9)], "sams": []},
	{"center": Vector2(112, -24), "flaks": [Vector2(-13, 8)], "sams": [Vector2(11, 7)]},
	{"center": Vector2(44, -146), "flaks": [Vector2(-14, 9), Vector2(15, -3)], "sams": [Vector2(2, 13)]},
]
const RADAR_OFFSET := Vector2(0, -8)
const SITE_RADIUS := 25.0

## Áreas aplainadas: {center, radius, height, clear}
var _pads: Array[Dictionary] = []


func _configure() -> void:
	half = 260.0
	limit = 222.0
	step = 4.0
	nav_cell = 1.0
	view_distance = 800.0
	player_spawn = Vector3(-16, 0, 194)
	dirt = MUD
	sea_level = WATER
	_noise.seed = 23
	_noise.frequency = 0.0075
	_noise.fractal_octaves = 3
	sky_top = Color(0.33, 0.5, 0.66)
	sky_horizon = Color(0.8, 0.85, 0.8)
	ambient = Color(0.66, 0.75, 0.68)
	fog = Color(0.72, 0.8, 0.75)
	fog_density = 0.0015
	sun_color = Color(1.0, 0.94, 0.8)
	sun_angle = Vector3(-46, 32, 0)
	shadow_distance = 160.0
	mountains = Color(0.25, 0.38, 0.24)
	_pad(BASE, 25.0, 1.0, 5.0)
	_pad(PICKUP, 24.0, 2.0, 5.0)
	for s in SITES:
		_pad(s.center, SITE_RADIUS, 9.0, 17.0)


## `clear` é a faixa em volta sem árvores altas, para o local ser visto do alto.
func _pad(center: Vector2, radius: float, lift: float, clear: float) -> void:
	_pads.append({"clear": clear, "center": center, "radius": radius, "height": maxf(_hills(center.x, center.y), 2.0) + lift})


func _hills(x: float, z: float) -> float:
	return _noise.get_noise_2d(x, z) * 24.0 + 6.0


func river_x(z: float) -> float:
	return sin(z * 0.014) * 55.0 + sin(z * 0.033 + 1.0) * 14.0


func height(x: float, z: float) -> float:
	var d := absf(x - river_x(z))
	var h := lerpf(WATER - 0.6, maxf(_hills(x, z), WATER + 1.6), smoothstep(8.0, 46.0, d))
	for p in _pads:
		var away := Vector2(x, z).distance_to(p.center)
		if away < p.radius * 1.8:
			h = lerpf(p.height, h, smoothstep(p.radius, p.radius * 1.8, away))
	var edge := maxf(absf(x), absf(z))
	return h + smoothstep(limit - 2.0, half - 4.0, edge) * (20.0 + _noise.get_noise_2d(x * 3.0, z * 3.0) * 18.0) * smoothstep(8.0, 60.0, d)


func radar_at(i: int) -> Vector2:
	return SITES[i].center + RADAR_OFFSET


func _tint(normal: Vector3, center: Vector3) -> Color:
	if center.y < WATER + 0.9:
		return Color(0.52, 0.45, 0.31)
	for p in _pads:
		var away := Vector2(center.x, center.z).distance_to(p.center)
		if away < p.radius * 0.8 + _noise.get_noise_2d(center.x * 8.0, center.z * 8.0) * 9.0:
			return MUD.lightened(0.12)
	var moss := clampf(_noise.get_noise_2d(center.x * 3.0 + 300.0, center.z * 3.0) * 1.6 + 0.4, 0.0, 1.0)
	return MUD.lerp(GRASS.lerp(MOSS, moss), clampf(normal.y * 7.0 - 5.2, 0.0, 1.0))


func _build() -> void:
	_build_water()
	_build_base()
	for s in SITES:
		_build_site(s)
	_build_pickup()
	_build_jungle()
	_grass(PAD, 8.3, GRASS)
	_grass(PICKUP, 5.5, MOSS)


func _build_water() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.36, 0.33, 0.86)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.12
	m.metallic_specular = 0.7
	var plane := PlaneMesh.new()
	plane.size = Vector2(half, half) * 2.0
	Kit.mesh(self, plane, Vector3(0, WATER, 0), m).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_base() -> void:
	# Pista de pouso com o H
	var p := ground(PAD.x, PAD.y)
	if not weather.is_empty():
		Night.light(self, p + Vector3(0, 5, 5), ACCENT, 14.0, 5.0)
		for i in 6:
			var edge := PICKUP + Vector2.from_angle(TAU * i / 6.0) * 10.0
			Night.beacon(self, ground(edge.x, edge.y, 0.18), Color("53ffab"))
	var deck := Kit.body(self, p)
	Kit.cylinder(deck, 7.5, 7.9, 0.16, Vector3(0, 0.04, 0), Color(0.3, 0.31, 0.3), Vector3.ZERO, 16)
	var s := CylinderShape3D.new()
	s.radius = 7.6
	s.height = 0.16
	Kit.collider(deck, s, Vector3(0, 0.04, 0))
	var white := Color(0.85, 0.84, 0.78)
	for x: float in [-1.3, 1.3]:
		Kit.box(deck, Vector3(0.5, 0.02, 4.4), Vector3(x, 0.13, 0), white)
	Kit.box(deck, Vector3(2.2, 0.02, 0.5), Vector3(0, 0.13, 0), white)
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
	# Tambores de combustível
	var fuel := Kit.body(self, at.call(15, 3))
	for i in 5:
		var o := Vector3((i % 3) * 0.75, 0.5, (i / 3) * 0.75)
		Kit.cylinder(fuel, 0.32, 0.32, 1.0, o, Color(0.55, 0.2, 0.13) if i % 2 == 0 else Color(0.3, 0.36, 0.26), Vector3.ZERO, 9)
	var pile := BoxShape3D.new()
	pile.size = Vector3(2.2, 1.0, 1.4)
	Kit.collider(fuel, pile, Vector3(0.75, 0.5, 0.35))


func _build_site(site: Dictionary) -> void:
	var c: Vector2 = site.center
	var at := func(o: Vector2) -> Vector3: return ground(c.x + o.x, c.y + o.y)
	for o: Vector2 in site.flaks:
		for i in 5:
			var a := i * TAU / 5.0 + 0.3
			var reach := 4.0
			if i == 2:
				# A de trás reforça a frente e deixa a passagem da guarnição.
				a = -0.33
				reach = 4.7
			_sandbags(at.call(o + Vector2(sin(a), cos(a)) * reach), a, 3.0)
	_tent(at.call(Vector2(-15, -9)), 0.5)
	_container(at.call(Vector2(14, -14)), -0.5, Color(0.45, 0.42, 0.28))
	_crates(at.call(Vector2(-4, 4)), 4)
	_crates(at.call(Vector2(6, -12)), 3)
	_sandbags(at.call(Vector2(-7, 19)), 0.2, 6.0)
	_sandbags(at.call(Vector2(8, 19)), -0.2, 6.0)


## Ruína de pedra onde a equipe se protege.
func _build_pickup() -> void:
	var at := func(x: float, z: float) -> Vector3: return ground(PICKUP.x + x, PICKUP.y + z)
	_wall_ruin(at.call(-11, -8), 0.7)
	_wall_ruin(at.call(-14, 3), PI / 2.0)
	_wall_ruin(at.call(-7, -14), 0.1)
	_sandbags(at.call(-10, 10), 2.4, 5.0)
	_crates(at.call(-12, -3), 3)
	Kit.rock(self, at.call(12, -13), Vector3(2.4, 1.8, 2.1), STONE.darkened(0.25), _rng)
	Kit.rock(self, at.call(15, 9), Vector3(1.8, 1.5, 2.2), STONE.darkened(0.3), _rng)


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
			var bank := absf(p.x - river_x(p.y))
			var roll := _rng.randf()
			var kind := 0 if roll < 0.62 else (1 if roll < 0.78 else 2)
			if bank < 24.0:
				kind = 2 # palmeiras na margem do rio
			var size := _rng.randi() % 3
			var at := ground(p.x, p.y, -0.2)
			var turned := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * SCALES[size])
			_plant(blocks, p, kind, Transform3D(turned, at))
			if maxf(absf(p.x), absf(p.y)) < limit + 8.0:
				trees.append({"at": at, "kind": kind, "scale": SCALES[size], "size": size})
	for key: Vector3i in blocks:
		var low := key.z == 3
		_draw_block(plant if low else kinds[key.z].mesh, blocks[key], low)
	_collide_trees(trees, kinds, SCALES)


func _is_free(p: Vector2, margin: float, tall: bool) -> bool:
	if absf(p.x) > half - 2.0 or absf(p.y) > half - 2.0 or absf(p.x - river_x(p.y)) < 13.0 + margin:
		return false
	for pad in _pads:
		if p.distance_to(pad.center) < pad.radius + (pad.clear if tall else margin):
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
		at.origin -= center
		mm.set_instance_transform(i, at)
		var leaf := Color(0.17, 0.36, 0.13).lerp(Color(0.42, 0.5, 0.17), _rng.randf() * 0.75)
		mm.set_instance_color(i, leaf.darkened(_rng.randf() * 0.2))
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
	var bark := Kit.mat(Color(0.34, 0.26, 0.18))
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
		[[_stem(0.24, 0.42, 8.0), Transform3D(Basis(), Vector3(0, 4.0, 0))]],
		[_ball(Vector3(0, 9.4, 0), 3.7, 0.68), _ball(Vector3(2.3, 8.1, 1.2), 2.6, 0.7), _ball(Vector3(-2.1, 8.5, -1.3), 2.8, 0.7)])
	return {"mesh": shape, "trunk": 0.4, "height": 8.0, "crown": 8.9, "radius": 3.5}


func _tall_tree() -> Dictionary:
	var shape := _tree_mesh(
		[[_stem(0.3, 0.62, 14.5), Transform3D(Basis(), Vector3(0, 7.2, 0))]],
		[_ball(Vector3(0, 15.0, 0), 4.9, 0.42), _ball(Vector3(1.4, 16.4, -0.8), 3.2, 0.5), _ball(Vector3(-2.6, 13.6, 1.8), 2.6, 0.5)])
	return {"mesh": shape, "trunk": 0.55, "height": 14.5, "crown": 15.0, "radius": 3.6}


func _palm() -> Dictionary:
	var leaves := []
	for i in 8:
		var turn := Basis(Vector3.UP, TAU * i / 8.0 + (i % 2) * 0.2)
		for k in 2:
			var blade := BoxMesh.new()
			blade.size = Vector3(0.75 - k * 0.25, 0.06, 1.9)
			var drop := -0.12 - k * 0.65
			leaves.append([blade, Transform3D(turn * Basis(Vector3.RIGHT, -drop), turn * Vector3(0, 9.1 - k * 0.75, -0.95 - k * 1.65))])
	var shape := _tree_mesh([[_stem(0.16, 0.3, 9.2), Transform3D(Basis(), Vector3(0, 4.6, 0))]], leaves)
	return {"mesh": shape, "trunk": 0.28, "height": 9.2, "crown": 9.0, "radius": 1.9}


## Folhagem baixa: só enfeite.
func _fern() -> ArrayMesh:
	var leaves := []
	for i in 6:
		var turn := Basis(Vector3.UP, TAU * i / 6.0)
		var blade := BoxMesh.new()
		blade.size = Vector3(0.34, 0.04, 1.3)
		leaves.append([blade, Transform3D(turn * Basis(Vector3.RIGHT, 0.65), turn * Vector3(0, 0.42, -0.55))])
	return _tree_mesh([], leaves)
