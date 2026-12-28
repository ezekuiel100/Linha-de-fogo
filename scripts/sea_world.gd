class_name SeaWorld
extends World
## Mar aberto: porta-aviões no centro, algumas ilhas em volta e o navio inimigo ao norte.

const GRASS := Color(0.32, 0.47, 0.24)
const ROCK := Color(0.47, 0.44, 0.4)
const FOAM := Color(0.86, 0.93, 0.96)
const ISLANDS: Array[Dictionary] = [
	{"center": Vector2(-720, -480), "radius": 200.0, "peak": 120.0},
	{"center": Vector2(860, -330), "radius": 160.0, "peak": 80.0},
	{"center": Vector2(300, -920), "radius": 175.0, "peak": 100.0},
	{"center": Vector2(-520, -1330), "radius": 220.0, "peak": 150.0},
	{"center": Vector2(-930, 620), "radius": 170.0, "peak": 90.0},
	{"center": Vector2(720, 820), "radius": 210.0, "peak": 110.0},
]
## Navio inimigo: posição e direção da proa.
const SHIP := Vector2(520, -1330)
const SHIP_YAW := 1.1
const PLAYER_START := Vector2(0.5, -4.0)
const TOP_CELL := 20.0

var carrier: Carrier

## Altura do relevo em quadros de TOP_CELL metros, com folga: consulta barata para os aviões.
var _tops := PackedFloat32Array()
var _tops_side := 0


func _configure() -> void:
	half = 2300.0
	# Raio da área de combate; passar dele faz o caça voltar.
	limit = 1900.0
	view_distance = 7000.0
	player_spawn = Vector3(PLAYER_START.x, 0, PLAYER_START.y)
	dirt = FOAM
	sea_level = 0.0
	_noise.seed = 11
	_noise.frequency = 0.011
	_noise.fractal_octaves = 3
	sky_top = Color(0.2, 0.43, 0.75)
	sky_horizon = Color(0.77, 0.87, 0.94)
	ambient = Color(0.7, 0.77, 0.84)
	fog = Color(0.74, 0.84, 0.92)
	fog_density = 0.00032
	sun_color = Color(1.0, 0.95, 0.84)
	sun_angle = Vector3(-40, 48, 0)
	shadow_distance = 280.0
	mountains = Color(0.36, 0.45, 0.42)


## Relevo das ilhas; no mar aberto, fica abaixo da água.
func _island(x: float, z: float) -> float:
	var h := -8.0
	for i in ISLANDS:
		var d: float = Vector2(x, z).distance_to(i.center) / i.radius
		if d < 1.3:
			# Cume arredondado: uma agulha no centro escaparia do piloto automático.
			var rise := maxf(1.0 - maxf(d, 0.12), 0.0)
			var rough := _noise.get_noise_2d(x, z)
			h = maxf(h, i.peak * pow(rise, 1.5) * (1.0 + rough * 1.3) + (1.0 - d) * 24.0 - 3.0 + rough * 5.0)
	return h


func height(x: float, z: float) -> float:
	if Carrier.deck_at(x, z):
		return Carrier.DECK
	return maxf(_island(x, z), 0.0)


func top(x: float, z: float) -> float:
	if absf(x) < 40.0 and absf(z) < 140.0:
		if Carrier.TOWER.grow(8.0).has_point(Vector2(x, z)):
			return Carrier.DECK + 28.0
		return Carrier.DECK if Carrier.deck_at(x, z) else 0.0
	if absf(x - SHIP.x) < 60.0 and absf(z - SHIP.y) < 60.0:
		var at := (Vector2(x, z) - SHIP).rotated(SHIP_YAW)
		return Ship.DECK + 14.0 if absf(at.x) < 12.0 and absf(at.y) < Ship.LENGTH / 2.0 + 8.0 else 0.0
	var ix := int((x + half) / TOP_CELL)
	var iz := int((z + half) / TOP_CELL)
	if ix < 0 or iz < 0 or ix >= _tops_side or iz >= _tops_side:
		return 0.0
	return _tops[ix * _tops_side + iz]


func _map_tops() -> void:
	_tops_side = int(half * 2.0 / TOP_CELL)
	_tops.resize(_tops_side * _tops_side)
	for i in ISLANDS:
		var reach := int(i.radius * 1.2 / TOP_CELL) + 1
		var cx := int((i.center.x + half) / TOP_CELL)
		var cz := int((i.center.y + half) / TOP_CELL)
		for ix in range(cx - reach, cx + reach + 1):
			for iz in range(cz - reach, cz + reach + 1):
				var mid := Vector2(ix + 0.5, iz + 0.5) * TOP_CELL - Vector2.ONE * half
				var h := 0.0
				for ox: float in [-15.0, -5.0, 5.0, 15.0]:
					for oz: float in [-15.0, -5.0, 5.0, 15.0]:
						h = maxf(h, _island(mid.x + ox, mid.y + oz))
				# Os picos da malha podem passar um pouco das amostras.
				_tops[ix * _tops_side + iz] = h + 10.0 if h > 1.0 else 0.0


func _tint(normal: Vector3, center: Vector3) -> Color:
	if center.y < 3.5:
		return Color(0.86, 0.78, 0.58)
	return ROCK.lerp(GRASS, clampf(normal.y * 6.0 - 4.1, 0.0, 1.0))


func _build_terrain() -> void:
	_build_sea()
	_map_tops()
	for i in ISLANDS:
		_build_island(i)


func _build_sea() -> void:
	var water := Kit.body(self, Vector3.ZERO)
	water.collision_layer = Game.LAYER_WORLD
	var box := BoxShape3D.new()
	box.size = Vector3(half * 4.0, 20.0, half * 4.0)
	Kit.collider(water, box, Vector3(0, -10, 0))
	var near := PlaneMesh.new()
	near.size = Vector2(half, half) * 2.0
	near.subdivide_width = 210
	near.subdivide_depth = 210
	var sea := Kit.mesh(self, near, Vector3.ZERO, _water(true))
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.extra_cull_margin = 5.0
	var far := PlaneMesh.new()
	far.size = Vector2(half, half) * 7.0
	Kit.mesh(self, far, Vector3(0, -2.6, 0), _water(false)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Ondas facetadas: cada triângulo tem um tom só, como no resto do cenário.
func _water(waves: bool) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform vec3 deep : source_color;
uniform vec3 light : source_color;
uniform float size = 1.0;
varying float lift;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = sin(w.x * 0.051 + TIME * 1.1) * 0.5 + sin(w.z * 0.066 - TIME * 0.9 + w.x * 0.021) * 0.45
		+ sin((w.x + w.z) * 0.12 + TIME * 1.6) * 0.3 + sin(w.x * 0.13 - w.z * 0.09 + TIME * 1.3) * 0.25;
	VERTEX.y += h * size;
	lift = h * size;
}
void fragment() {
	vec3 flat_n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float far = smoothstep(250.0, 1500.0, length(VERTEX));
	NORMAL = normalize(mix(flat_n, up, max(far, 1.0 - size)));
	float slope = dot(flat_n, normalize((VIEW_MATRIX * vec4(0.6, 0.5, 0.62, 0.0)).xyz));
	float tone = clamp(0.35 + lift * 0.2 + (slope - 0.5) * 2.4 * size, 0.0, 1.0);
	ALBEDO = mix(deep, light, mix(tone, 0.38, far));
	ROUGHNESS = 0.45;
	SPECULAR = 0.35;
}
"""
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("deep", Color(0.04, 0.2, 0.31))
	m.set_shader_parameter("light", Color(0.15, 0.44, 0.53))
	m.set_shader_parameter("size", 0.85 if waves else 0.0)
	return m


func _build_island(island: Dictionary) -> void:
	const CELL := 13.0
	var reach: float = island.radius * 1.12
	var n := int(reach * 2.0 / CELL)
	var corner: Vector2 = island.center - Vector2.ONE * n * CELL / 2.0
	var at := func(ix: int, iz: int) -> Vector3:
		var h := hash(Vector2i(ix, iz))
		var x := corner.x + (ix + (float(h % 1000) / 1000.0 - 0.5) * 0.6) * CELL
		var z := corner.y + (iz + (float((h / 1000) % 1000) / 1000.0 - 0.5) * 0.6) * CELL
		return Vector3(x, _island(x, z), z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in n:
		for iz in n:
			var a: Vector3 = at.call(ix, iz)
			var b: Vector3 = at.call(ix + 1, iz)
			var c: Vector3 = at.call(ix, iz + 1)
			var d: Vector3 = at.call(ix + 1, iz + 1)
			for tri: Array in [[a, b, d], [a, d, c]]:
				if maxf(maxf(tri[0].y, tri[1].y), tri[2].y) < -2.0:
					continue
				var normal: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
				st.set_color(_tint(normal, (tri[0] + tri[1] + tri[2]) / 3.0).lightened(_rng.randf() * 0.07))
				st.set_normal(normal)
				for v: Vector3 in tri:
					st.add_vertex(v)
	var shape := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	var target := Kit.body(self, Vector3.ZERO)
	Kit.mesh(target, shape, Vector3.ZERO, m)
	Kit.collider(target, shape.create_trimesh_shape(), Vector3.ZERO)
	_plant_island(island)


func _plant_island(island: Dictionary) -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 1.7
	ball.radial_segments = 7
	ball.rings = 3
	var places: Array[Transform3D] = []
	for i in 150:
		var p: Vector2 = island.center + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * island.radius * 0.85
		var h := _island(p.x, p.y)
		if h > 6.0 and h < island.peak * 0.6:
			places.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(3.0, 6.5)), Vector3(p.x, h + 1.5, p.y)))
	_scatter(ball, places, Color(0.2, 0.37, 0.17), Color(0.36, 0.48, 0.2), 1.0)


func _scatter(shape: Mesh, places: Array[Transform3D], dark: Color, light: Color, roughness: float) -> void:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = roughness
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = shape
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		mm.set_instance_color(i, dark.lerp(light, _rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Ilhas distantes, só cenário.
func _build_horizon() -> void:
	for i in 9:
		var a := TAU * i / 9.0 + _rng.randf_range(-0.25, 0.25)
		var d := _rng.randf_range(3300.0, 4600.0)
		var h := _rng.randf_range(140.0, 330.0)
		Kit.mountain(self, Vector3(cos(a) * d, -20.0, sin(a) * d), h * _rng.randf_range(1.8, 3.0), h, mountains, _rng)


func _build() -> void:
	carrier = Carrier.new()
	add_child(carrier)
	if not weather.is_empty():
		for x: float in [-17.5, -0.5]:
			for z in range(-24, 121, 12):
				var color := Color("58ffae") if z >= 108 else Color("61cfff")
				Night.beacon(carrier, Vector3(x, Carrier.DECK + 0.09, z), color)
		for z in range(-120, -24, 12):
			for x: float in [-11, -1]:
				Night.beacon(carrier, Vector3(x, Carrier.DECK + 0.09, z), ACCENT)
		Night.light(carrier, Vector3(-5, Carrier.DECK + 5, -5), Color("9bdfff"), 18.0, 7.0)
	_build_clouds()


## Nuvens de blocos arredondados: dão noção de velocidade e altura. Dá para atravessar.
func _build_clouds() -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 1.5
	ball.radial_segments = 8
	ball.rings = 4
	var places: Array[Transform3D] = []
	for i in 58:
		var p := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 2500.0
		var mid := Vector3(p.x, _rng.randf_range(260.0, 520.0), p.y)
		var size := _rng.randf_range(16.0, 38.0)
		var turn := _rng.randf() * TAU
		for k in 6:
			var off := Vector3((k - 2.5) * size * 0.62, _rng.randf_range(-0.1, 0.35) * size, _rng.randf_range(-0.5, 0.5) * size)
			var s := size * (1.0 - absf(k - 2.5) * 0.2) * _rng.randf_range(0.8, 1.1)
			places.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * 0.62, s)), mid + off.rotated(Vector3.UP, turn)))
	_scatter(ball, places, Color(0.9, 0.93, 0.96), Color(1, 1, 1), 1.0)


## Paredes invisíveis na borda do convés, para ninguém cair no mar a pé.
func _build_limits() -> void:
	var deck := Carrier.PLATES[0]
	var mid := deck.get_center()
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var b := Kit.body(self, Vector3(mid.x + side.x * (deck.size.x / 2.0 + 0.3), Carrier.DECK, mid.y + side.y * (deck.size.y / 2.0 + 0.3)))
		b.collision_layer = Game.LAYER_LIMIT
		var s := BoxShape3D.new()
		s.size = Vector3(1.0, 12.0, deck.size.y + 2.0) if side.x != 0.0 else Vector3(deck.size.x + 2.0, 12.0, 1.0)
		Kit.collider(b, s, Vector3.ZERO)


## Só o convés: a guarnição do navio inimigo não sai do lugar.
func _bake() -> void:
	var deck := Carrier.PLATES[0].grow(-1.0)
	var nm := NavigationMesh.new()
	nm.cell_size = nav_cell
	nm.vertices = PackedVector3Array([
		Vector3(deck.position.x, Carrier.DECK, deck.position.y), Vector3(deck.end.x, Carrier.DECK, deck.position.y),
		Vector3(deck.end.x, Carrier.DECK, deck.end.y), Vector3(deck.position.x, Carrier.DECK, deck.end.y)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	navigation_mesh = nm
