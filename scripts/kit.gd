class_name Kit
## Peças low poly montadas por código: caixas, cilindros e pedras de cor sólida.

## Só as instâncias mudam de cor, posição ou escala. As malhas são compartilhadas
## para que o Forward+ possa desenhar peças idênticas numa mesma chamada.
static var _boxes: Dictionary[Vector3, BoxMesh] = {}
static var _cylinders: Dictionary[Vector4, CylinderMesh] = {}
static var _spheres: Dictionary[Vector4, SphereMesh] = {}
static var _materials: Dictionary = {}
static var _colors: StandardMaterial3D


static func clear_cache() -> void:
	_boxes.clear()
	_cylinders.clear()
	_spheres.clear()
	_materials.clear()


static func mat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var key := [color, glow]
	if not _materials.has(key):
		_materials[key] = new_material(color, glow)
	return _materials[key]


## Cores sorteadas durante o combate podem ser liberadas junto com o efeito.
static func new_material(color: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


static func mesh(parent: Node3D, shape: Mesh, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shape
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func box_mesh(size: Vector3) -> BoxMesh:
	var b: BoxMesh = _boxes.get(size)
	if not b:
		b = BoxMesh.new()
		b.size = size
		_boxes[size] = b
	return b


static func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	return mesh(parent, box_mesh(size), pos, mat(color), rot)


static func sphere_mesh(radius: float, height: float, sides: int, rings: int) -> SphereMesh:
	var key := Vector4(radius, height, sides, rings)
	var ball: SphereMesh = _spheres.get(key)
	if not ball:
		ball = SphereMesh.new()
		ball.radius = radius
		ball.height = height
		ball.radial_segments = sides
		ball.rings = rings
		_spheres[key] = ball
	return ball


## Preencha as peças antes de adicionar o grupo à cena. Assim a interpolação
## só acompanha o movimento do objeto inteiro, sem deslocar as peças na montagem.
static func colored_batch(shape: Mesh, count: int) -> MultiMeshInstance3D:
	if not _colors:
		_colors = StandardMaterial3D.new()
		_colors.vertex_color_use_as_albedo = true
		_colors.vertex_color_is_srgb = true
		_colors.roughness = 0.95
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = shape
	batch.instance_count = count
	var group := MultiMeshInstance3D.new()
	group.multimesh = batch
	group.material_override = _colors
	return group


static func cylinder_mesh(r_top: float, r_bottom: float, height: float, sides: int) -> CylinderMesh:
	var key := Vector4(r_top, r_bottom, height, sides)
	var c: CylinderMesh = _cylinders.get(key)
	if not c:
		c = CylinderMesh.new()
		c.top_radius = r_top
		c.bottom_radius = r_bottom
		c.height = height
		c.radial_segments = sides
		c.rings = 1
		_cylinders[key] = c
	return c


static func cylinder(parent: Node3D, r_top: float, r_bottom: float, height: float, pos: Vector3,
		color: Color, rot := Vector3.ZERO, sides := 8) -> MeshInstance3D:
	return mesh(parent, cylinder_mesh(r_top, r_bottom, height, sides), pos, mat(color), rot)


static func body(parent: Node3D, pos: Vector3, yaw := 0.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Game.LAYER_WORLD | Game.LAYER_SOLID
	b.collision_mask = 0
	b.position = pos
	b.rotation.y = yaw
	parent.add_child(b)
	return b


static func collider(target: Node3D, shape: Shape3D, pos: Vector3, rot := Vector3.ZERO) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = pos
	c.rotation = rot
	target.add_child(c)


static func solid_box(target: Node3D, size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	box(target, size, pos, color, rot)
	var s := BoxShape3D.new()
	s.size = size
	collider(target, s, pos, rot)


## Montanha facetada: anéis irregulares que se fecham em um pico.
static func mountain(parent: Node3D, pos: Vector3, radius: float, h: float, color: Color, rng: RandomNumberGenerator) -> void:
	const SIDES := 9
	var levels := [[1.0, 0.0], [0.68, 0.3], [0.36, 0.66]]
	var rings: Array = []
	for level: Array in levels:
		var ring: Array[Vector3] = []
		for i in SIDES:
			var a := TAU * (i + rng.randf_range(-0.25, 0.25)) / SIDES
			var r: float = radius * level[0] * rng.randf_range(0.78, 1.2)
			ring.append(Vector3(cos(a) * r, h * (level[1] + rng.randf_range(-0.06, 0.08)), sin(a) * r))
		rings.append(ring)
	var peak := Vector3(rng.randf_range(-0.1, 0.1) * radius, h, rng.randf_range(-0.1, 0.1) * radius)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		var j := (i + 1) % SIDES
		for k in rings.size() - 1:
			_face(st, rings[k][i], rings[k][j], rings[k + 1][j])
			_face(st, rings[k][i], rings[k + 1][j], rings[k + 1][i])
		_face(st, rings[-1][i], rings[-1][j], peak)
	mesh(parent, st.commit(), pos, mat(color))


## Corpo facetado que liga contornos sucessivos, todos com o mesmo número de pontos:
## fuselagens e cascos. A origem precisa ficar dentro do corpo.
static func loft(parent: Node3D, rings: Array[PackedVector3Array], pos: Vector3, color: Color, open_edge := -1) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := rings[0].size()
	for k in rings.size() - 1:
		for i in n:
			if i == open_edge:
				continue
			var j := (i + 1) % n
			_face(st, rings[k][i], rings[k][j], rings[k + 1][j])
			_face(st, rings[k][i], rings[k + 1][j], rings[k + 1][i])
	for cap: PackedVector3Array in [rings[0], rings[-1]]:
		for i in range(1, n - 1):
			_face(st, cap[0], cap[i], cap[i + 1])
	return mesh(parent, st.commit(), pos, mat(color))


## Hexágono no plano XY, usado nos contornos de fuselagens.
static func hexagon(z: float, half_w: float, half_h: float, y := 0.0) -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(half_w, y, z), Vector3(half_w * 0.55, y + half_h, z), Vector3(-half_w * 0.55, y + half_h, z),
		Vector3(-half_w, y, z), Vector3(-half_w * 0.6, y - half_h, z), Vector3(half_w * 0.6, y - half_h, z)])


## Chapa com contorno convexo dado em (x, z): asas, lemes e conveses.
static func slab(parent: Node3D, outline: PackedVector2Array, thickness: float, pos: Vector3, color: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var mid := Vector2.ZERO
	for p in outline:
		mid += p / outline.size()
	var rings: Array[PackedVector3Array] = []
	for s: float in [0.5, -0.5]:
		var ring := PackedVector3Array()
		for p in outline:
			ring.append(Vector3(p.x - mid.x, s * thickness, p.y - mid.y))
		rings.append(ring)
	var mi := loft(parent, rings, pos + Basis.from_euler(rot) * Vector3(mid.x, 0, mid.y), color)
	mi.rotation = rot
	return mi


## Triângulo com normal própria (sem suavização), voltado para fora da origem.
static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.dot(a + b + c) < 0.0:
		n = -n
		var tmp := b
		b = c
		c = tmp
	for v: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)


## Icosaedro deformado com faces planas; serve para pedras.
static func rock(parent: Node3D, pos: Vector3, size: Vector3, color: Color, rng: RandomNumberGenerator) -> void:
	var p := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [
		Vector3(-1, p, 0), Vector3(1, p, 0), Vector3(-1, -p, 0), Vector3(1, -p, 0),
		Vector3(0, -1, p), Vector3(0, 1, p), Vector3(0, -1, -p), Vector3(0, 1, -p),
		Vector3(p, 0, -1), Vector3(p, 0, 1), Vector3(-p, 0, -1), Vector3(-p, 0, 1)]
	for i in v.size():
		v[i] = v[i].normalized() * rng.randf_range(0.75, 1.1) * size
	var faces := [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in faces:
		_face(st, v[f[0]], v[f[1]], v[f[2]])
	var target := body(parent, pos, rng.randf() * TAU)
	mesh(target, st.commit(), Vector3.ZERO, mat(color))
	var hull := ConvexPolygonShape3D.new()
	hull.points = PackedVector3Array(v)
	collider(target, hull, Vector3.ZERO)
