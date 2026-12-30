class_name CityWorld
extends World
## A avenida liga o caminhão ao cinema. As transversais e as vielas dos
## dois lados dão acesso às portas de serviço sem passar pela praça.

const SITES: Array[Dictionary] = [
	{"title": "Mercado", "center": Vector3(-18, 0, 10), "offset": Vector3(-4, 0, -3), "color": Color("d56b37")},
	{"title": "Clínica", "center": Vector3(18, 0, -12), "offset": Vector3(4, 0, -3), "color": Color("168a88")},
	{"title": "Cinema", "center": Vector3(0, 0, -34), "offset": Vector3(-4, 0, -3), "color": Color("ad3543")},
]
const EXIT := Vector3(0, 0, 43)
const GREEN := Color("51f5a0")
const GLASS := Color("243b4d")
const TRIM := Color("e5ddc3")
const DARK := Color("373f48")
const CONCRETE := Color("989487")
const PAINT := [Color("c78c6a"), Color("829ba3"), Color("ddbb82"), Color("8fa89b"), Color("b5735d"), Color("bdb5a6")]

# Janelas, molduras e faixas viárias compartilham um lote por material.
var _details := {}


func _configure() -> void:
	half = 140
	step = 4
	limit = 51
	player_spawn = Vector3(0, 0, 40)
	dirt = Color("686866")
	sky_top = Color("367fb2")
	sky_horizon = Color("f8dfb7")
	fog = Color("b8c5c6")
	fog_density = 0.004
	sun_angle = Vector3(-51, 32, 0)
	shadow_distance = 104


func _tint(_normal: Vector3, _center: Vector3) -> Color:
	return Color("51545a")


func _build_horizon() -> void:
	for i in 42:
		var angle := TAU * i / 42
		var h := _rng.randf_range(15, 65)
		var p := Vector3(sin(angle), 0, cos(angle)) * _rng.randf_range(86, 117)
		var color := Color("6d8092").lightened(_rng.randf_range(0, 0.26))
		Kit.box(self, Vector3(16, h + 1, 14), p + Vector3.UP * (h - 1) / 2, color)
		Kit.box(self, Vector3(9, 3, 8), p + Vector3.UP * (h + 1.5), color.darkened(0.14))
		for j in range(5, int(h), 4):
			_detail(Vector3(16.1, 1.6, 14.1), p + Vector3.UP * j, Color("536677"))


func _detail(size: Vector3, pos: Vector3, tint: Color, yaw := 0.0, glow := 0.0) -> void:
	var material := Kit.mat(tint, glow)
	var pieces: Array = _details.get_or_add(material, [])
	pieces.append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), pos))


func _batch() -> void:
	for mat: Material in _details:
		var pieces: Array = _details[mat]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = Kit.box_mesh(Vector3.ONE)
		batch.instance_count = pieces.size()
		for i in pieces.size():
			batch.set_instance_transform(i, pieces[i])
		var group := MultiMeshInstance3D.new()
		group.multimesh = batch
		group.material_override = mat
		add_child(group)
	_details.clear()


func _build() -> void:
	# Fachadas no perímetro fecham as ruas.
	for side in 4:
		var yaw := side * PI / 2
		for i in range(-2, 3):
			var p := Vector3(i * 20, 0, -56).rotated(Vector3.UP, yaw)
			_block(p, 20, 10, _rng.randi_range(3, 7), yaw, true)
	for s: int in [-1, 1]:
		_block(Vector3(14.5 * s, 0, 38), 14, 13, 3, -s * PI / 2)
		_block(Vector3(35 * s, 0, 38), 15, 13, 4, PI)
		_block(Vector3(36 * s, 0, 11), 13, 16, 3, 0)
		_block(Vector3(37 * s, 0, -11), 12, 14, 5, 0)
		_block(Vector3(19 * s, 0, -35), 13, 15, 4, 0)
		_block(Vector3(36 * s, 0, -35), 14, 15, 3, 0)
	_block(Vector3(16, 0, 12), 15, 16, 4, -PI / 2)
	_block(Vector3(-16, 0, -11), 14, 16, 3, PI / 2)
	for i in SITES.size():
		_shop(i)
	_streets()
	_checkpoint()
	_batch()


func _block(pos: Vector3, w: float, d: float, floors: int, yaw: float, edge := false) -> void:
	var h := 3.3 * floors
	var color: Color = PAINT[_rng.randi_range(0, PAINT.size() - 1)]
	var b := Kit.body(self, pos, yaw)
	Kit.solid_box(b, Vector3(w, h, d), Vector3.UP * h / 2, color)
	_detail(Vector3(w + 0.6, 0.36, d + 0.6), pos + Vector3.UP * h, TRIM, yaw)
	_detail(Vector3(w + 0.3, 0.24, d + 0.3), pos + Vector3.UP * 3.2, DARK, yaw)
	if not edge:
		_detail(Vector3(w + 2.3, 0.08, d + 2.3), pos, CONCRETE, yaw)
		Kit.cylinder(b, 1.25, 1.05, 1.6, Vector3(2, h + 0.92, 1), GLASS)
		Kit.cylinder(b, 1.32, 1.32, 0.13, Vector3(2, h + 1.77, 1), DARK)
	for face in (1 if edge else 4):
		var angle := yaw + face * PI / 2
		var width := w if face % 2 == 0 else d
		var depth := d if face % 2 == 0 else w
		var front := pos + Vector3(0, 0, depth / 2).rotated(Vector3.UP, angle)
		_windows(front, width, angle, 1, floors - 1)
		# Portas de enrolar, marquises e pilares das lojas fechadas.
		var rot := Basis(Vector3.UP, angle)
		for s: int in [-1, 1]:
			var mid := front + rot.x * width * s * 0.24
			_detail(Vector3(width * 0.39, 2.8, 0.1), mid + Vector3.UP * 1.4, DARK, angle)
			for j in 6:
				_detail(Vector3(width * 0.38, 0.06, 0.14), mid + Vector3.UP * (0.35 + j * 0.43), METAL, angle)
			_detail(Vector3(0.6, 3, 0.26), front + rot * Vector3(s * (width / 2 - 0.3), 1.5, 0), TRIM, angle)
		if face == 0:
			_detail(Vector3(w - 1, 0.2, 1.4), front + rot * Vector3(0, 2.92, 0.64), color.darkened(0.32), angle)


func _windows(front: Vector3, width: float, angle: float, start: int, floors: int) -> void:
	var rot := Basis(Vector3.UP, angle)
	var cols := int(width / 3.2)
	for row in range(start, start + floors):
		for col in cols:
			var x := width * ((col + 0.5) / cols - 0.5)
			var p := front + rot * Vector3(x, 1.73 + 3.3 * row, 0)
			var lit := Game.night and _rng.randf() < 0.23
			_detail(Vector3(1.78, 1.86, 0.1), p, TRIM, angle)
			_detail(Vector3(1.57, 1.63, 0.15), p, Color("ffc277") if lit else GLASS, angle, 0.85 if lit else 0.0)
			_detail(Vector3(0.07, 1.64, 0.18), p, DARK, angle)
			_detail(Vector3(1.96, 0.11, 0.42), p + Vector3.DOWN * 0.9, TRIM, angle)


func _shop(i: int) -> void:
	var site := SITES[i]
	var pos: Vector3 = site.center
	var color: Color = site.color
	var b := Kit.body(self, pos)
	Sfx.room(b, AABB(Vector3(-8, 0, -6), Vector3(16, 3.6, 12)))
	_detail(Vector3(18, 0.08, 14), pos, CONCRETE)
	_detail(Vector3(15.9, 0.1, 11.9), pos, TRIM)
	# Duas saídas largas. Os painéis nas paredes laterais admitem brechas.
	for s: int in [-1, 1]:
		Kit.solid_box(b, Vector3(6.6, 3.6, 0.3), Vector3(s * 4.7, 1.8, -6), TRIM)
		Kit.solid_box(b, Vector3(2.8, 1, 0.3), Vector3(0, 3.1, s * 6), TRIM)
		# Vitrine aberta entre o peitoril e a viga.
		for x: float in [2.1, 7.3]:
			Kit.solid_box(b, Vector3(1.4, 3.6, 0.3), Vector3(s * x, 1.8, 6), color)
		for y: float in [0.5, 3.1]:
			Kit.solid_box(b, Vector3(3.8, 1, 0.3), Vector3(s * 4.7, y, 6), TRIM)
		for z: float in [-4.5, 4.5]:
			Kit.solid_box(b, Vector3(0.32, 3.6, 3), Vector3(8 * s, 1.8, z), TRIM)
		Kit.solid_box(b, Vector3(0.32, 1, 6), Vector3(s * 8, 3.1, 0), TRIM)
		for z: float in [-1.5, 1.5]:
			_section(b, Vector3(3, 2.6, 0.32), Vector3(s * 8, 1.3, z), PI / 2, TRIM)
		# Balcões deixam a passagem do meio livre.
		Kit.solid_box(b, Vector3(4.1, 1.06, 0.9), Vector3(4.3 * s, 0.53, 0.35), color)
		Kit.box(b, Vector3(4.3, 0.1, 1), Vector3(4.3 * s, 1.08, 0.35), DARK)
		Kit.box(b, Vector3(2.5, 0.06, 0.35), Vector3(3.8 * s, 3.55, -2), TRIM).material_override = Kit.mat(TRIM, 1.3)
		Night.light(b, Vector3(3.8 * s, 3, -2), Color("fff0cf"), 7, 1.7)
	Kit.solid_box(b, Vector3(16.4, 6.6, 12.4), Vector3(0, 6.9, 0), PAINT[i])
	_detail(Vector3(17, 0.34, 13), pos + Vector3.UP * 10.2, TRIM)
	for face in 4:
		var angle := face * PI / 2
		var depth := 6.2 if face % 2 == 0 else 8.2
		_windows(pos + Vector3(0, 0, depth).rotated(Vector3.UP, angle), 16 if face % 2 == 0 else 12, angle, 1, 2)
	Kit.solid_box(b, Vector3(16.6, 0.28, 2.8), Vector3(0, 3.7, 7.35), color)
	Kit.box(b, Vector3(10, 1.28, 0.24), Vector3(0, 3.35, 8.7), color)
	_sign(b, site.title.to_upper(), Vector3(0, 3.36, 8.85), 0.012)
	_sign(b, "SAÍDA", Vector3(0, 3.03, -5.8), 0.006)
	_interior(b, i, color)
	for s: int in [-1, 1]:
		Night.beacon(b, Vector3(s * 1.65, 2.55, -6.18), color)
		if Game.night:
			Night.light(b, Vector3(s * 3, 3, 7.9), color.lightened(0.2), 6, 2)
	if i == 0:
		for j in 16:
			_detail(Vector3(0.99, 0.24, 2.8), pos + Vector3(j - 7.5, 3.52, 7.34), color if j % 2 else TRIM)
		for j in 7:
			_detail(Vector3(0.44, 0.33, 0.56), pos + Vector3(2.7 + j * 0.54, 1.29, 0.38), PAINT[j % 4])
	elif i == 1:
		for x: int in [-6, 6]:
			for size: Vector3 in [Vector3(0.36, 1.34, 0.12), Vector3(1.34, 0.36, 0.12)]:
				_detail(size, pos + Vector3(x, 3.57, 8.8), GREEN, 0, 1.4)
	else:
		for x in range(-16, 17):
			for y: float in [2.8, 3.9]:
				_detail(Vector3(0.12, 0.12, 0.12), pos + Vector3(x * 0.3, y, 8.86), ACCENT, 0, 2)
		Kit.box(b, Vector3(5.5, 1.65, 0.16), Vector3(0, 8.6, 6.42), DARK)
		_sign(b, "R I O", Vector3(0, 8.62, 6.54), 0.021)
		Kit.solid_box(b, Vector3(4.1, 0.72, 0.25), Vector3(4, 4.17, 8.55), color)


func _interior(b: StaticBody3D, i: int, color: Color) -> void:
	Kit.box(b, Vector3(2.64, 0.73, 0.06), Vector3(0, 3.03, -5.84), Color("17644a"))
	for s: int in [-1, 1]:
		var x := 4.7 * s
		var back := b.position + Vector3(x, 0, -5.8)
		_detail(Vector3(6.6, 0.42, 0.12), back + Vector3.UP * 2.82, color)
		match i:
			0:
				# Gôndolas de mantimentos ao longo da parede.
				Kit.solid_box(b, Vector3(4.6, 2.13, 0.46), Vector3(x, 1.07, -5.56), WOOD)
				for j in 4:
					var shelf := back + Vector3(0, 0.28 + j * 0.48, 0.56)
					_detail(Vector3(4.72, 0.08, 0.5), shelf, TRIM)
					for k in 11:
						_detail(Vector3(0.33, 0.35, 0.25), shelf + Vector3((k - 5) * 0.4, 0.2, 0), PAINT[(k / 3 + j) % PAINT.size()])
			1:
				# Armários de medicamentos e terminal na recepção.
				Kit.solid_box(b, Vector3(3, 2.3, 0.55), Vector3(x, 1.15, -5.56), METAL)
				for k in range(-1, 2):
					var door := back + Vector3(k * 0.98, 1.2, 0.54)
					_detail(Vector3(0.95, 2.1, 0.08), door, TRIM)
					_detail(Vector3(0.1, 0.25, 0.1), door + Vector3(0.33, 0, 0.07), METAL)
					for size: Vector3 in [Vector3(0.16, 0.58, 0.1), Vector3(0.58, 0.16, 0.1)]:
						_detail(size, door + Vector3(0, 0.41, 0.05), color)
				Kit.box(b, Vector3(0.78, 0.58, 0.15), Vector3(x, 1.42, 0.3), DARK)
				Kit.box(b, Vector3(0.68, 0.47, 0.02), Vector3(x, 1.42, 0.22), GLASS)
			2:
				# Poltronas e cartazes da sala de exibição.
				Kit.solid_box(b, Vector3(4, 0.53, 0.78), Vector3(x, 0.27, -5.23), DARK)
				for k in 5:
					var seat := back + Vector3((k - 2) * 0.8, 0.55, 0.52)
					_detail(Vector3(0.71, 0.15, 0.72), seat, color)
					_detail(Vector3(0.71, 0.64, 0.22), seat + Vector3(0, 0.37, -0.28), color)
				for j in range(-1, 2):
					var panel := back + Vector3(j * 1.65, 1.95, 0)
					_detail(Vector3(1.21, 1.35, 0.1), panel, DARK)
					_detail(Vector3(1.08, 1.22, 0.12), panel, PAINT[j + 2])
					_detail(Vector3(1.08, 0.43, 0.14), panel + Vector3.DOWN * 0.28, GLASS)
					_sign(b, ["MAR", "SERRA", "ILHA"][j + 1], panel - b.position + Vector3(0, 0.25, 0.08), 0.0035)


func _sign(parent: Node3D, title: String, pos: Vector3, scale_px: float) -> void:
	var label := Label3D.new()
	label.text = title
	label.font_size = 80
	label.outline_size = 0
	label.pixel_size = scale_px
	label.position = pos
	label.modulate = Color("fff5da")
	parent.add_child(label)


func _streets() -> void:
	for z in range(-25, 44, 5):
		for x: float in [-0.16, 0.16]:
			_detail(Vector3(0.1, 0.02, 3.2), Vector3(x, 0, z), ACCENT)
	for z in [-22, 0, 25]:
		for s: int in [-1, 1]:
			for x in range(11, 47, 5):
				_detail(Vector3(2.8, 0.02, 0.14), Vector3(s * x, 0, z), TRIM)
			for x in range(-5, 6):
				_detail(Vector3(0.55, 0.024, 2.1), Vector3(x, 0, z + s * 4.8), TRIM)
	for s: int in [-1, 1]:
		for z in [-17, 5, 19, 33]:
			_lamp(Vector3(s * 6.4, 0, z), s)
		for p: Vector2 in [Vector2(9, 27), Vector2(26, 21), Vector2(28, -20), Vector2(33, 1), Vector2(11, -31)]:
			_tree(Vector3(s * p.x, 0, p.y))
		_barrier(Vector3(s * 8, 0, -22), PI / 2)
	# O caminhão protege o desembarque do fogo das janelas do mercado.
	_truck(Vector3(-5.3, 0, 28), PI / 2)
	_barrier(Vector3(3.9, 0, 29), -0.17)
	_car(Vector3(0, 0, 23), 1.24, Color("b54c39"))
	_car(Vector3(4, 0, 11), -0.24, Color("497488"))
	_car(Vector3(-16, 0, 1), PI / 2, TRIM)
	_car(Vector3(20, 0, 1), 1.92, Color("c78a38"))
	_car(Vector3(-4, 0, -16), 0.24, Color("648388"))
	_truck(Vector3(-2.8, 0, 9), 0.1)
	_sandbags(Vector3(1.4, 0, -7), 0, 5)
	_sandbags(Vector3(-13, 0, 21), 0.23, 4)
	_crates(Vector3(12, 0, 23), 3)
	_crates(Vector3(-31, 0, -22), 4)
	_crates(Vector3(26, 0, -1), 3)
	_ammo_crate(Vector3(-6, 0, 36))
	_ammo_crate(Vector3(10, 0, 2))
	_ammo_crate(Vector3(-11, 0, -21))


func _lamp(p: Vector3, side: int) -> void:
	var b := Kit.body(self, p)
	Kit.solid_box(b, Vector3(0.19, 5.6, 0.19), Vector3.UP * 2.8, DARK)
	Kit.box(b, Vector3(2, 0.14, 0.15), Vector3(-side, 5.5, 0), DARK)
	Kit.box(b, Vector3(1.1, 0.18, 0.48), Vector3(-side * 2, 5.4, 0), METAL)
	_detail(Vector3(0.97, 0.1, 0.42), p + Vector3(-side * 2, 5.26, 0), TRIM, 0, 1.8)
	if Game.night:
		Night.light(b, Vector3(-side * 2, 5, 0), Color("ffbc73"), 11, 3.6)
	if p.z == 19 or p.z == -17:
		Kit.box(b, Vector3(0.5, 1.24, 0.38), Vector3(0, 3.5, 0), DARK)
		for j in 3:
			var color := Color("ff5132") if j == 0 else GLASS
			Kit.cylinder(b, 0.15, 0.15, 0.08, Vector3(0, 3.88 - j * 0.38, 0.21), color,
				Vector3(PI / 2, 0, 0)).material_override = Kit.mat(color, 2.0 if j == 0 else 0.0)


func _tree(p: Vector3) -> void:
	var b := Kit.body(self, p)
	Kit.solid_box(b, Vector3(2.2, 0.76, 2.2), Vector3.UP * 0.38, CONCRETE)
	Kit.box(b, Vector3(2, 0.08, 2), Vector3.UP * 0.77, WOOD)
	Kit.solid_box(b, Vector3(0.34, 3.8, 0.34), Vector3.UP * 2, WOOD)
	for j in 3:
		var at := Vector3(j - 1, 4.1 + (1.1 if j == 1 else 0.0), j * 0.46 - 0.4)
		Kit.mountain(b, at, 1.85, 1.78, Color("567649").lightened(j * 0.07), _rng)
		Kit.cylinder(b, 1.75, 0.56, 1.1, at + Vector3.DOWN * 0.46, Color("426148"), Vector3.ZERO, 7)


func _car(p: Vector3, yaw: float, paint: Color) -> void:
	var b := Kit.body(self, p, yaw)
	Kit.solid_box(b, Vector3(1.94, 0.67, 4.5), Vector3(0, 0.69, 0), paint)
	Kit.solid_box(b, Vector3(1.76, 0.65, 2.35), Vector3(0, 1.31, 0.2), GLASS)
	Kit.box(b, Vector3(1.84, 0.1, 2.48), Vector3(0, 1.66, 0.2), paint)
	for s: int in [-1, 1]:
		Kit.box(b, Vector3(1.98, 0.17, 0.12), Vector3(0, 0.49, 2.25 * s), DARK)
		Kit.box(b, Vector3(0.11, 0.62, 0.14), Vector3(s * 0.88, 1.32, 0.22), paint)
		Kit.box(b, Vector3(0.51, 0.19, 0.06), Vector3(s * 0.67, 0.86, -2.25), TRIM)
		Kit.box(b, Vector3(0.51, 0.19, 0.06), Vector3(s * 0.67, 0.86, 2.25), Color("a42927"))
		for z: float in [-1.43, 1.43]:
			Kit.cylinder(b, 0.39, 0.39, 0.28, Vector3(s * 0.92, 0.39, z), Color("212026"), Vector3(0, 0, PI / 2), 12)
			Kit.cylinder(b, 0.22, 0.22, 0.03, Vector3(s * 1.07, 0.39, z), METAL, Vector3(0, 0, PI / 2))


func _barrier(p: Vector3, yaw: float) -> void:
	var b := Kit.body(self, p, yaw)
	Kit.solid_box(b, Vector3(3.7, 1.05, 0.65), Vector3.UP * 0.525, CONCRETE)
	Kit.box(b, Vector3(3.7, 0.28, 0.68), Vector3.UP * 0.81, DARK)
	for j in range(-3, 4):
		Kit.box(b, Vector3(0.23, 0.29, 0.7), Vector3(0.5 * j, 0.81, 0), ACCENT, Vector3(0, 0, -0.3))


func _checkpoint() -> void:
	_truck(EXIT + Vector3.BACK * 4.5, PI)
	_detail(Vector3(1.7, 1.48, 0.06), EXIT + Vector3(0, 1.76, 1.78), DARK)
	_detail(Vector3(1.86, 0.15, 0.56), EXIT + Vector3(0, 0.67, 1.53), METAL)
	for s: int in [-1, 1]:
		Night.beacon(self, EXIT + Vector3(0.9 * s, 1.03, 1.71), GREEN)
		for z in [-3, 1]:
			Night.beacon(self, EXIT + Vector3(2.8 * s, 0.12, z), GREEN)
		_detail(Vector3(0.14, 0.04, 4), EXIT + Vector3(s * 2.8, 0, -1), GREEN, 0, 1.2)
	Night.light(self, EXIT + Vector3.UP * 2, GREEN, 6, 1.5)


func _define_enemies() -> void:
	# Patrulhas nas transversais, sentinelas nas lojas e atirador na marquise.
	enemy_spawns = [
		{"pos": Vector3(-13, 0.1, 19), "tower": false, "route": [Vector3(-23, 0, 19), Vector3(-10, 0, 19)]},
		{"pos": Vector3(18, 0.1, 23), "tower": false, "route": [Vector3(23, 0, 23), Vector3(15, 0, 23)]},
		{"pos": Vector3(-14, 0.1, 13), "tower": false, "route": []},
		{"pos": Vector3(-28, 0.1, 3), "tower": false, "route": [Vector3(-28, 0, 18), Vector3(-28, 0, -12)]},
		{"pos": Vector3(16, 0.1, 3), "tower": false, "route": [Vector3(23, 0, 3), Vector3(12, 0, 3)]},
		{"pos": Vector3(-12, 0.1, -2), "tower": false, "route": [Vector3(-23, 0, -2), Vector3(-4, 0, -2)]},
		{"pos": Vector3(14, 0.1, -9), "tower": false, "route": []},
		{"pos": Vector3(28, 0.1, -8), "tower": false, "route": [Vector3(28, 0, 16), Vector3(28, 0, -18)]},
		{"pos": Vector3(2, 0.1, -9), "tower": false, "route": [], "kind": Enemy.Kind.HEAVY},
		{"pos": Vector3(-19, 0.1, -23), "tower": false, "route": [Vector3(-10, 0, -23), Vector3(-26, 0, -23)]},
		{"pos": Vector3(18, 0.1, -22), "tower": false, "route": [Vector3(10, 0, -22), Vector3(24, 0, -22)]},
		{"pos": Vector3(-4, 0.1, -31), "tower": false, "route": [], "kind": Enemy.Kind.OFFICER},
		{"pos": Vector3(4, 3.99, -26.5), "tower": true, "route": [], "kind": Enemy.Kind.SNIPER},
	]
