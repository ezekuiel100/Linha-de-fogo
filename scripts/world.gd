class_name World
extends NavigationRegion3D
## Base dos mapas: céu, terreno, limites, navegação e construções reaproveitáveis.
## Cada missão tem seu mapa no arquivo *_world.gd correspondente.

const WallSection := preload("res://scripts/wall_section.gd")
const Night := preload("res://scripts/night.gd")

const SAND := Color(0.8, 0.62, 0.39)
const SAND_DARK := Color(0.68, 0.49, 0.3)
const CLAY := Color(0.76, 0.6, 0.43)
const CLAY_DARK := Color(0.58, 0.43, 0.3)
const WOOD := Color(0.45, 0.31, 0.19)
const CANVAS := Color(0.45, 0.47, 0.31)
const BAG := Color(0.68, 0.59, 0.41)
const METAL := Color(0.3, 0.32, 0.34)
const ACCENT := Color(0.95, 0.65, 0.2)
const STONE := Color(0.6, 0.48, 0.37)

## Cor da terra levantada por tiros e explosões no mapa atual.
static var dirt := SAND_DARK
## Nível do mar, onde tiros e explosões não deixam marca; sem mar, fica abaixo de tudo.
static var sea_level := -INF

## Metade do lado do terreno, distância até a parede invisível e tamanho das células.
var half := 100.0
var limit := 76.0
var step := 2.0
var nav_cell := 0.25
## Folga entre o caminho da infantaria e as paredes.
var nav_radius := 0.5
## Em mapas com tanques, os sacos de areia cedem ao peso e às explosões.
var weak_sandbags := false
var player_spawn := Vector3.ZERO

## Vazio durante o dia. À noite recebe o perfil da missão antes de montar o mapa.
var weather: Dictionary = {}
var sky_top := Color(0.24, 0.47, 0.75)
var sky_horizon := Color(0.93, 0.8, 0.62)
var ambient := Color(0.78, 0.7, 0.64)
var fog := Color(0.9, 0.77, 0.6)
var fog_density := 0.002
var sun_color := Color(1.0, 0.92, 0.78)
var sun_angle := Vector3(-42, -52, 0)
var shadow_distance := 130.0
## Até onde a câmera desenha.
var view_distance := 500.0
var mountains := STONE

## Locais das caixas de munição.
var ammo_points: Array[Vector3] = []
## Cada item: {pos, tower, route}, com "kind" (Enemy.Kind) e "yaw" opcionais
var enemy_spawns: Array[Dictionary] = []

## Navegação à parte para os tanques, que são largos demais para a da infantaria.
var tank_map := RID()

var _env: Environment
var _sun: DirectionalLight3D
var _foliage: ShaderMaterial
## Folhas e água recebem o mesmo vento das pás.
var _wind_materials: Array[ShaderMaterial] = []
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 42
	sea_level = -INF
	_configure()
	NavigationServer3D.map_set_cell_size(get_world_3d().navigation_map, nav_cell)
	_build_environment()
	_build_terrain()
	_build()
	_build_limits()
	_define_enemies()
	_bake()


## Um material para todas as folhas do mapa. A selva tem no máximo dois helicópteros.
func _leaf_material() -> ShaderMaterial:
	if not _foliage:
		_foliage = ShaderMaterial.new()
		_foliage.shader = preload("res://scripts/foliage.gdshader")
		_wind_materials.append(_foliage)
	return _foliage


func _process(_delta: float) -> void:
	if _wind_materials.is_empty():
		return
	var aircraft := get_tree().get_nodes_in_group("airframes")
	for i in 2:
		var wind := Vector4.ZERO
		if i < aircraft.size():
			var model: Airframe = aircraft[i]
			var p := model.rotor.global_position
			wind = Vector4(p.x, p.y, p.z, model.rotor_power)
		for material in _wind_materials:
			material.set_shader_parameter("rotor_a" if i == 0 else "rotor_b", wind)


## Tufos ao redor da área de pouso. Um único lote, sem colisões.
func _grass(center: Vector2, radius: float, tint: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var blade := PrismMesh.new()
	blade.size = Vector3(0.16, 0.72, 0.058)
	# A origem de cada instância fica na raiz para que só a ponta se curve.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(blade, 0, Transform3D(Basis.IDENTITY, Vector3.UP * 0.36))
	st.set_material(_leaf_material())
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = st.commit()
	batch.instance_count = 48 * 9
	for i in 48:
		var p := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(radius, radius + 4.0)
		for j in 9:
			var turn := Basis(Vector3.UP, TAU * j / 9.0)
			var tilt := turn * Basis(Vector3.RIGHT, rng.randf_range(0.2, 1.0))
			var shape := tilt.scaled(Vector3.ONE * rng.randf_range(0.65, 1.25))
			var at := ground(p.x, p.y, -0.06) + turn.z * 0.14
			batch.set_instance_transform(i * 9 + j, Transform3D(shape, at))
			batch.set_instance_color(i * 9 + j, tint.lightened(rng.randf() * 0.16))
	var patch := MultiMeshInstance3D.new()
	patch.multimesh = batch
	patch.extra_cull_margin = 1.0
	patch.visibility_range_end = 120.0
	add_child(patch)


func _exit_tree() -> void:
	Kit.clear_cache()
	if tank_map.is_valid():
		NavigationServer3D.free_rid(tank_map)
		tank_map = RID()


func tank_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(tank_map, from, to, true)


func _bake_tank_map() -> void:
	tank_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(tank_map, 1.0)
	NavigationServer3D.map_set_cell_height(tank_map, 0.25)
	NavigationServer3D.map_set_active(tank_map, true)
	var nm := NavigationMesh.new()
	nm.cell_size = 1.0
	nm.cell_height = 0.25
	nm.agent_radius = 3.0
	nm.agent_height = 3.0
	# Menor que uma caixa, senão a rota passaria por cima dela.
	nm.agent_max_climb = 0.75
	nm.agent_max_slope = 35.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	# Sem os objetos frágeis: o tanque passa por cima deles.
	nm.geometry_collision_mask = Game.LAYER_GROUND | Game.LAYER_SOLID
	nm.filter_baking_aabb = AABB(Vector3(-limit, -30, -limit), Vector3(limit * 2, 80, limit * 2))
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, source, self)
	NavigationServer3D.bake_from_source_geometry_data(nm, source)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	add_child(region)
	region.set_navigation_map(tank_map)


## Ajusta tamanho, cores e ruído antes da montagem.
func _configure() -> void:
	pass


## Coloca construções, cobertura e vegetação.
func _build() -> void:
	pass


func _define_enemies() -> void:
	pass


func height(_x: float, _z: float) -> float:
	return 0.0


## Altura do que uma aeronave precisa evitar, incluindo o que há sobre o terreno.
func top(x: float, z: float) -> float:
	return height(x, z)


## O helicóptero acompanha o relevo de perto, inclusive nos circuitos de treino.
func chopper_height(x: float, z: float) -> float:
	return height(x, z)


## Cor de um triângulo do terreno, conforme a inclinação e o lugar.
func _tint(normal: Vector3, _center: Vector3) -> Color:
	return SAND_DARK.lerp(SAND, clampf(normal.y * 6.0 - 5.0, 0.0, 1.0))


func ground(x: float, z: float, offset := 0.0) -> Vector3:
	return Vector3(x, height(x, z) + offset, z)


func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_horizon
	sky_mat.ground_horizon_color = sky_horizon
	sky_mat.ground_bottom_color = sky_horizon.darkened(0.15)
	sky_mat.sky_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Luz ambiente puxada para o quente, senão as sombras ficam azuladas.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_sky_contribution = 0.3
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_radius = 1.4
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.fog_enabled = true
	env.fog_light_color = fog
	env.fog_density = fog_density
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = sun_angle
	sun.light_color = sun_color
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	if not weather.is_empty():
		Night.apply(self, env, sun)
	add_child(sun)
	_env = env
	_sun = sun
	_apply_quality()
	Settings.video_changed.connect(_apply_quality)
	_build_horizon()


func _apply_quality() -> void:
	var q := Settings.QUALITY[Settings.quality]
	_env.ssao_enabled = q.ssao
	_sun.directional_shadow_mode = q.splits
	_sun.directional_shadow_max_distance = shadow_distance * q.reach


## Montanhas ao fundo, só cenário.
func _build_horizon() -> void:
	for i in 22:
		var a := TAU * i / 22.0 + _rng.randf_range(-0.1, 0.1)
		var d := _rng.randf_range(170.0, 250.0) * half / 100.0
		var h := _rng.randf_range(35.0, 80.0) * sqrt(half / 100.0)
		Kit.mountain(self, Vector3(cos(a) * d, -8.0, sin(a) * d), h * _rng.randf_range(1.0, 1.4), h,
			mountains.lerp(dirt, _rng.randf()).darkened(0.12), _rng)


func _vertex(ix: int, iz: int, cell: float) -> Vector3:
	var h := hash(Vector2i(ix, iz))
	var dx := (float(h % 1000) / 1000.0 - 0.5) * 0.6
	var dz := (float((h / 1000) % 1000) / 1000.0 - 0.5) * 0.6
	return ground(-half + (ix + dx) * cell, -half + (iz + dz) * cell)


## A face é plana. Cor e normal valem para os três vértices.
func _terrain_face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	st.set_color(_tint(normal, (a + b + c) / 3.0).lightened(_rng.randf() * 0.07))
	st.set_normal(normal)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _build_terrain() -> void:
	var cells := int(half * 2.0 / step)
	# Cada vértice serve a até seis triângulos: calcula a altura uma vez só.
	var grid := PackedVector3Array()
	for ix in cells + 1:
		for iz in cells + 1:
			grid.append(_vertex(ix, iz, step))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in cells:
		for iz in cells:
			var k := ix * (cells + 1) + iz
			var a := grid[k]
			var b := grid[k + cells + 1]
			var c := grid[k + 1]
			var d := grid[k + cells + 2]
			if (ix + iz) % 2 == 0:
				_terrain_face(st, a, b, d)
				_terrain_face(st, a, d, c)
			else:
				_terrain_face(st, a, b, c)
				_terrain_face(st, b, d, c)
	var terrain_mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	var target := Kit.body(self, Vector3.ZERO)
	# Os tanques seguem a altura do terreno por conta própria, sem colidir com ele.
	target.collision_layer = Game.LAYER_WORLD | Game.LAYER_GROUND
	Kit.mesh(target, terrain_mesh, Vector3.ZERO, m)
	Kit.collider(target, terrain_mesh.create_trimesh_shape(), Vector3.ZERO)


func _build_limits() -> void:
	# Paredes invisíveis; ficam em outra camada para não parar balas nem virar rota.
	for side in 4:
		var b := Kit.body(self, Vector3.ZERO, side * PI / 2.0)
		b.collision_layer = Game.LAYER_LIMIT
		var s := BoxShape3D.new()
		s.size = Vector3(limit * 2.0 + 4.0, 80.0, 2.0)
		Kit.collider(b, s, Vector3(0, 20, limit + 1.0))


func _bake() -> void:
	var nm := NavigationMesh.new()
	nm.cell_size = nav_cell
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = Game.LAYER_WORLD
	nm.agent_radius = maxf(nav_radius, nav_cell)
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	nm.filter_baking_aabb = AABB(Vector3(-limit, -20, -limit), Vector3(limit * 2, 60, limit * 2))
	navigation_mesh = nm
	bake_navigation_mesh(false)


# --- Construções -----------------------------------------------------------

func _section(target: Node3D, size: Vector3, center: Vector3, yaw: float, tint: Color) -> void:
	var panel := WallSection.new()
	panel.position = center
	panel.rotation.y = yaw
	target.add_child(panel)
	panel.build(size, tint)


## A viga contínua e os cantos sustentam o telhado mesmo depois de uma explosão.
func _wall(target: Node3D, center: Vector3, length: float, h: float, yaw: float,
		open_w: float, open_low: float, open_high: float) -> void:
	const T := 0.3
	const POST := 0.48
	var b := Basis(Vector3.UP, yaw)
	var rot := Vector3(0, yaw, 0)
	Kit.solid_box(target, Vector3(length, h - open_high, T), center + Vector3.UP * (h + open_high) / 2, CLAY, rot)
	var side := (length - open_w) / 2.0 - POST
	for s: float in [-1.0, 1.0]:
		var corner := center + b * Vector3(s * (length - POST) / 2, open_high / 2, 0)
		Kit.solid_box(target, Vector3(POST, open_high, T), corner, CLAY_DARK, rot)
		var at := center + b * Vector3(s * (open_w + side) / 2, open_high / 2, 0)
		_section(target, Vector3(side, open_high, T), at, yaw, CLAY)
	if open_low > 0.0:
		_section(target, Vector3(open_w, open_low, T), center + Vector3.UP * open_low / 2, yaw, CLAY)


func _house(pos: Vector3, yaw: float, w: float, d: float) -> Vector3:
	const H := 3.1
	var b := Kit.body(self, pos, yaw)
	Sfx.room(b, AABB(Vector3(-w / 2, 0, -d / 2), Vector3(w, H, d)))
	_wall(b, Vector3(0, 0, d / 2.0), w, H, 0.0, 1.6, 0.0, 2.3)
	_wall(b, Vector3(0, 0, -d / 2.0), w, H, 0.0, 1.4, 1.0, 2.1)
	_wall(b, Vector3(-w / 2.0, 0, 0), d, H, PI / 2.0, 1.4, 1.0, 2.1)
	_wall(b, Vector3(w / 2.0, 0, 0), d, H, PI / 2.0, 1.4, 1.0, 2.1)
	Kit.solid_box(b, Vector3(w + 0.7, 0.25, d + 0.7), Vector3(0, H + 0.12, 0), CLAY_DARK)
	for s: float in [-1.0, 1.0]:
		Kit.box(b, Vector3(w + 0.7, 0.4, 0.25), Vector3(0, H + 0.42, s * (d / 2.0 + 0.22)), CLAY)
		Kit.box(b, Vector3(0.25, 0.4, d + 0.7), Vector3(s * (w / 2.0 + 0.22), H + 0.42, 0), CLAY)
	for i in 4:
		Kit.box(b, Vector3(0.18, 0.18, 0.6), Vector3(lerpf(-w * 0.4, w * 0.4, i / 3.0), H - 0.25, d / 2.0 + 0.3), WOOD)
	var table := Vector3(-w / 2.0 + 1.4, 0.4, -d / 2.0 + 1.0)
	Kit.solid_box(b, Vector3(1.8, 0.8, 0.9), table, WOOD)
	return pos + Basis(Vector3.UP, yaw) * (table + Vector3(0, 0.4, 0))


func _tent(pos: Vector3, yaw: float) -> void:
	var b := Kit.body(self, pos, yaw)
	var prism := PrismMesh.new()
	prism.size = Vector3(4.4, 2.7, 5.4)
	Kit.mesh(b, prism, Vector3(0, 1.35, 0), Kit.mat(CANVAS))
	Kit.collider(b, prism.create_convex_shape(), Vector3(0, 1.35, 0))
	for s: float in [-1.0, 1.0]:
		var flap := PrismMesh.new()
		flap.size = Vector3(1.5, 2.0, 0.05)
		Kit.mesh(b, flap, Vector3(0, 1.0, s * 2.71), Kit.mat(CANVAS.darkened(0.5)))


func _tower(pos: Vector3) -> void:
	var b := Kit.body(self, pos)
	for x: float in [-1.2, 1.2]:
		for z: float in [-1.2, 1.2]:
			Kit.solid_box(b, Vector3(0.22, 6.4, 0.22), Vector3(x, 3.2, z), WOOD)
	Kit.solid_box(b, Vector3(3.0, 0.2, 3.0), Vector3(0, 3.95, 0), WOOD)
	for i in 4:
		var yaw := i * PI / 2.0
		var off := Basis(Vector3.UP, yaw) * Vector3(0, 4.45, 1.4)
		Kit.solid_box(b, Vector3(2.8, 0.8, 0.12), off, WOOD.lightened(0.1), Vector3(0, yaw, 0))
		var brace := Basis(Vector3.UP, yaw) * Vector3(0, 2.0, 1.2)
		Kit.box(b, Vector3(3.6, 0.12, 0.1), brace, WOOD, Vector3(0, yaw, 0.85))
	Kit.cylinder(b, 0.1, 2.6, 1.1, Vector3(0, 6.9, 0), CANVAS, Vector3(0, PI / 4.0, 0), 4)


func _sandbags(pos: Vector3, yaw: float, length: float) -> void:
	var b: StaticBody3D = Crushable.make(self, pos, yaw, false) if weak_sandbags else Kit.body(self, pos, yaw)
	var s := BoxShape3D.new()
	s.size = Vector3(length, 1.05, 0.65)
	Kit.collider(b, s, Vector3(0, 0.52, 0))
	# Uma barreira inteira se deforma com o corpo ao ser esmagada.
	var n := int(length / 0.7)
	var bags := Kit.colored_batch(Kit.box_mesh(Vector3.ONE), 4 * n)
	bags.visibility_range_end = _detail_range(0.66)
	var batch := bags.multimesh
	for row in 4:
		var size := Vector3(0.66, 0.25, 0.6 - row * 0.04)
		for i in n:
			var x := (i - (n - 1) / 2.0) * 0.7 + (0.16 if row % 2 == 1 else -0.16)
			var index := row * n + i
			batch.set_instance_color(index, BAG.darkened(_rng.randf() * 0.15))
			var turn := Basis(Vector3.UP, _rng.randf_range(-0.08, 0.08))
			batch.set_instance_transform(index, Transform3D(turn.scaled_local(size), Vector3(x, 0.13 + row * 0.26, 0)))
	b.add_child(bags)


func _detail_range(_size: float) -> float:
	return 0.0


func _container(pos: Vector3, yaw: float, color: Color) -> void:
	var b := Kit.body(self, pos, yaw)
	Kit.solid_box(b, Vector3(6.0, 2.6, 2.4), Vector3(0, 1.3, 0), color)
	for i in 14:
		for z: float in [-1.22, 1.22]:
			Kit.box(b, Vector3(0.18, 2.3, 0.08), Vector3(-2.7 + i * 0.415, 1.3, z), color.darkened(0.18))


func _truck(pos: Vector3, yaw: float) -> void:
	var b := Kit.body(self, pos, yaw)
	var paint := Color(0.42, 0.44, 0.3)
	Kit.solid_box(b, Vector3(2.1, 0.5, 5.6), Vector3(0, 0.85, 0), METAL)
	Kit.solid_box(b, Vector3(2.1, 1.3, 1.5), Vector3(0, 1.75, -1.6), paint)
	Kit.solid_box(b, Vector3(2.0, 0.6, 0.9), Vector3(0, 1.3, -2.7), paint)
	Kit.box(b, Vector3(1.8, 0.6, 0.05), Vector3(0, 1.95, -2.37), Color(0.12, 0.16, 0.2))
	Kit.solid_box(b, Vector3(2.2, 1.5, 3.4), Vector3(0, 1.85, 1.0), CANVAS)
	for x: float in [-1.0, 1.0]:
		for z: float in [-2.1, 0.7, 1.9]:
			Kit.cylinder(b, 0.48, 0.48, 0.35, Vector3(x, 0.48, z), Color(0.1, 0.1, 0.1), Vector3(0, 0, PI / 2.0), 10)


func _crates(pos: Vector3, count: int) -> void:
	var spots := [Vector3(0, 0.5, 0), Vector3(1.15, 0.5, 0.15), Vector3(0.5, 1.5, 0.05), Vector3(-0.1, 0.5, 1.15)]
	var b := Kit.body(self, pos, _rng.randf() * TAU)
	for i in count:
		var yaw := Vector3(0, _rng.randf_range(-0.12, 0.12), 0)
		Kit.solid_box(b, Vector3.ONE, spots[i], WOOD.lightened(0.12), yaw)
		Kit.box(b, Vector3(1.04, 0.14, 1.04), spots[i] + Vector3(0, 0.4, 0), WOOD, yaw)
		Kit.box(b, Vector3(1.04, 0.14, 1.04), spots[i] - Vector3(0, 0.4, 0), WOOD, yaw)


func _ammo_crate(pos: Vector3) -> void:
	var b := Kit.body(self, pos, _rng.randf_range(-0.4, 0.4))
	Kit.solid_box(b, Vector3(1.2, 0.55, 0.7), Vector3(0, 0.27, 0), Color(0.24, 0.36, 0.22))
	Kit.box(b, Vector3(1.24, 0.1, 0.74), Vector3(0, 0.5, 0), Color(0.18, 0.27, 0.17))
	Kit.box(b, Vector3(0.5, 0.18, 0.02), Vector3(0, 0.27, 0.36), Color.YELLOW).material_override = Kit.mat(Color(1.0, 0.8, 0.2), 0.8)
	ammo_points.append(pos)


func _wall_ruin(pos: Vector3, yaw: float) -> void:
	var b := Kit.body(self, pos, yaw)
	var heights := [1.2, 2.1, 1.5, 0.8]
	for i in 4:
		var h: float = heights[i]
		_section(b, Vector3(1.5, h + 1.0, 0.4), Vector3(-2.25 + i * 1.5, h / 2.0 - 0.5, 0), 0.0, CLAY.darkened(i * 0.03))


func _cactus(pos: Vector3) -> void:
	var b := Kit.body(self, pos, _rng.randf() * TAU)
	var green := Color(0.34, 0.48, 0.27)
	var h := _rng.randf_range(1.6, 3.0)
	Kit.cylinder(b, 0.2, 0.25, h, Vector3(0, h / 2.0, 0), green, Vector3.ZERO, 7)
	for s: float in [-1.0, 1.0]:
		var y := h * _rng.randf_range(0.4, 0.6)
		Kit.cylinder(b, 0.12, 0.12, 0.6, Vector3(s * 0.4, y, 0), green, Vector3(0, 0, PI / 2.0), 6)
		Kit.cylinder(b, 0.12, 0.13, 0.8, Vector3(s * 0.65, y + 0.33, 0), green, Vector3.ZERO, 6)
	var shape := CylinderShape3D.new()
	shape.radius = 0.25
	shape.height = h
	Kit.collider(b, shape, Vector3(0, h / 2.0, 0))
