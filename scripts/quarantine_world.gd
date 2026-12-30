class_name QuarantineWorld
extends World
## Ilha do Farol. A avenida passa pela vila e a estrada leste contorna a mata.
const PORT := Vector3(-62, 0, 82)
const TOWER := Vector3(-99, 0, -22)
const STATION := Vector3(-48, 0, 28)
const CLINIC := Vector3(-64, 0, -8)
const POWER := Vector3(-31, 0, -45)
const CINEMA := Vector3(6, 0, -36)
const LAB := Vector3(41, 0, -74)
const GARAGE := Vector3(83, 0, -36)
const BELFRY := Vector3(5, 0, 9)
const RUIN := Vector3(25, 0, 5)
const PAD := Vector3(46, 0, 81)
const RADIO := PAD + Vector3(-9, 1.2, 2)
const CARD := STATION + Vector3(3, 1.1, -2)
const SAMPLE := LAB + Vector3(3, 1.3, -2)
const SWITCH := POWER + Vector3(0, 1.1, 1)
const RELAY := POWER + Vector3(4, 1.1, 1)
const GREEN := Color("6affbd")
const RED := Color("f24935")
const BLUE := Color("73cbff")
const INK := Color("202933")
const ROAD := Color("3e4548")
const CONCRETE := Color("85877f")
const ROAD_PATH := [Vector3(41, 0, -63), Vector3(83, 0, -53), GARAGE, Vector3(83, 0, 42), Vector3(55, 0, 74)]
const TRAIL := [Vector3(41, 0, -63), Vector3(34, 0, -24), Vector3(12, 0, 14), Vector3(12, 0, 36), Vector3(36, 0, 68)]
const VILLAGE := [PORT, Vector3(-62, 0, 40), Vector3(-31, 0, 40), Vector3(-31, 0, -34), Vector3(6, 0, -23), Vector3(6, 0, -62), Vector3(41, 0, -63)]
const APPROACHES := [Vector3(-10, 0, 69), Vector3(13, 0, 34), Vector3(82, 0, 44), Vector3(63, 0, 32)]
const HIDES := [Vector3(53, 0, -80), Vector3(22, 0, -50), Vector3(75, 0, -46),
	Vector3(60, 0, -10), Vector3(-6, 0, -30), Vector3(7, 0, 8), Vector3(32, 0, 19),
	Vector3(66, 0, 25), Vector3(26, 0, 52), Vector3(68, 0, 63), Vector3(18, 0, 86),
	Vector3(-39, 0, 25), Vector3(-56, 0, -14), Vector3(-81, 0, 52)]

var card_model: MeshInstance3D
var sample_model: MeshInstance3D
var film := Node3D.new()
var lab_lights := Node3D.new()
var power_light := Node3D.new()
var road_tree := Node3D.new()
var bell: CemeteryBell
var _beam := SpotLight3D.new()


func _configure() -> void:
	half = 155
	limit = 126
	step = 2.5
	nav_radius = 0.5
	player_spawn = PORT
	dirt = Color("515d43")
	sea_level = -1.9


func height(x: float, z: float) -> float:
	return -clampf((Vector2(x, z).length() - 122.0) * 0.85, 0, 9)


func _tint(_n: Vector3, p: Vector3) -> Color:
	if p.length() > 115:
		return Color("928567")
	return Color("465742") if p.x > -17 else Color("53594f")


func _build_horizon() -> void:
	Kit.box(self, Vector3(950, 0.25, 950), Vector3.UP * (sea_level - 0.125), Color("1d4555"))
	for i in 14:
		var v := Vector2.from_angle(i * TAU / 14.0) * _rng.randf_range(150, 210)
		Kit.mountain(self, Vector3(v.x, -4, v.y), 32, _rng.randf_range(9, 42), Color("34494f"), _rng)


func _build_limits() -> void:
	for i in 32:
		var b := Kit.body(self, Vector3.ZERO, i * TAU / 32.0)
		b.collision_layer = Game.LAYER_LIMIT
		var s := BoxShape3D.new()
		s.size = Vector3(25, 35, 2)
		Kit.collider(b, s, Vector3(0, 10, 121))


func _build() -> void:
	_road(ROAD_PATH, 10, ROAD)
	_road(VILLAGE, 8, ROAD)
	_road([Vector3(-90, 0, 4), Vector3(-31, 0, 4)], 7, ROAD)
	_road([Vector3(-31, 0, 40), Vector3(-5, 0, 64), PAD], 7, ROAD)
	_road(TRAIL, 5, Color("736550"))
	_harbor()
	_village()
	_lab()
	_forest()
	_cemetery_gate()
	_helipad()
	for p: Vector3 in [Vector3(-54, 0, 34), Vector3(-28, 0, -39), Vector3(50, 0, -66), Vector3(77, 0, -35), PAD + Vector3(8, 0, -3)]:
		_ammo_crate(p)


func _road(path: Array, width: float, tint: Color) -> void:
	for i in range(1, path.size()):
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		var d := b - a
		var rot := Vector3(0, atan2(d.x, d.z), 0)
		Kit.box(self, Vector3(width, 0.04, d.length() + width * 0.55), (a + b) * 0.5 + Vector3.UP * 0.01, tint, rot)
		if tint == ROAD:
			for j in range(3, int(d.length()), 7):
				Kit.box(self, Vector3(0.14, 0.02, 2.4), a + d.normalized() * j + Vector3.UP * 0.035, Color("cfbc79"), rot)


func _sign(parent: Node3D, at: Vector3, title: String, tint: Color, yaw := 0.0) -> void:
	var sign_board := Kit.box(parent, Vector3(maxf(4, title.length() * 0.48), 0.93, 0.12), at, INK, Vector3.UP * yaw)
	var label := Label3D.new()
	label.text = title
	label.font_size = 64
	label.pixel_size = 0.01
	label.modulate = tint
	label.outline_size = 0
	label.position.z = 0.08
	sign_board.add_child(label)


func _harbor() -> void:
	Kit.box(self, Vector3(14, 0.44, 45), Vector3(-62, -0.17, 101), WOOD)
	for s in [-1, 1]:
		_container(PORT + Vector3(s * 9, 0, -8), 0, Color("864439") if s < 0 else Color("385e67"))
		for j in 6:
			Kit.cylinder(self, 0.22, 0.22, 4, PORT + Vector3(s * 6, -1, 3 + j * 7), WOOD)
		_lamp(PORT + Vector3(5 * s, 0, -7), ACCENT)
	_sign(self, PORT + Vector3(0, 4.2, -6.8), "ILHA DO FAROL", ACCENT)
	Kit.box(self, Vector3(10, 0.2, 0.18), PORT + Vector3(0, 4, -7), METAL)
	_crates(Vector3(-66, 0, 62), 3)
	_truck(Vector3(-50, 0, 56), 0.45)
	var tower := Kit.body(self, TOWER)
	var shape := CylinderShape3D.new()
	shape.height = 24
	shape.radius = 3.6
	Kit.collider(tower, shape, Vector3.UP * 12)
	for j in 6:
		Kit.cylinder(tower, 3.5 - j * 0.24, 3.74 - j * 0.24, 4, Vector3.UP * (j * 4 + 2), RED if j % 2 else Color("e1ddcc"))
	Kit.cylinder(tower, 3.6, 3.2, 0.5, Vector3.UP * 24, INK)
	Kit.cylinder(tower, 2, 2, 3, Vector3.UP * 25.6, ACCENT).material_override = Kit.mat(ACCENT, 3)
	Kit.cylinder(tower, 0.6, 2.8, 1.5, Vector3.UP * 27.5, RED)
	_beam.position = Vector3(0, 26, 0)
	_beam.rotation.x = -0.31
	_beam.spot_range = 127
	_beam.spot_angle = 10
	_beam.light_energy = 14
	_beam.light_color = Color("ffe29a")
	tower.add_child(_beam)


func _process(delta: float) -> void:
	super(delta)
	_beam.rotation.y += delta * 0.45


func _lamp(p: Vector3, tint: Color) -> void:
	Kit.cylinder(self, 0.07, 0.11, 4, p + Vector3.UP * 2, METAL)
	Night.beacon(self, p + Vector3.UP * 4, tint)
	Night.light(self, p + Vector3.UP * 3.7, tint, 12, 2.1)


## Saídas opostas de 4 m permitem perseguir sem prender o chefe no interior.
func _building(center: Vector3, title: String, paint: Color) -> StaticBody3D:
	var b := Kit.body(self, center)
	Sfx.room(b, AABB(Vector3(-8, 0, -6), Vector3(16, 5, 12)))
	Kit.box(b, Vector3(17, 0.1, 13), Vector3.ZERO, CONCRETE)
	for s in [-1, 1]:
		Kit.solid_box(b, Vector3(0.35, 5, 12), Vector3(8 * s, 2.5, 0), paint)
		for end in [-1, 1]:
			Kit.solid_box(b, Vector3(6, 5, 0.32), Vector3(5 * s, 2.5, end * 6), paint)
			Kit.box(b, Vector3(3.1, 1.7, 0.37), Vector3(5 * s, 2.4, end * 6), INK)
			for col in [-1, 1]:
				Kit.box(b, Vector3(1.38, 1.46, 0.39), Vector3(5 * s + 0.76 * col, 2.4, end * 6), Color("385063"))
		Kit.solid_box(b, Vector3(4, 0.65, 0.32), Vector3(0, 4.67, 6 * s), paint)
		Night.beacon(b, Vector3(1.86 * s, 3.9, 6.2), GREEN)
	Kit.solid_box(b, Vector3(16.6, 0.4, 12.6), Vector3.UP * 5.2, INK)
	Kit.box(b, Vector3(7.5, 0.12, 2.5), Vector3(0, 4.32, 7.1), METAL)
	_sign(b, Vector3(0, 4.95, 7.9), title, Color("fff3c5"))
	Night.light(b, Vector3.UP * 4, Color("d7ecff"), 10, 1.75)
	Night.light(b, Vector3(0, 3.9, 8), ACCENT, 9, 1.2)
	return b


func _village() -> void:
	var office := _building(STATION, "DELEGACIA", Color("394c65"))
	Kit.solid_box(office, Vector3(2.6, 1, 1), Vector3(3, 0.5, -2), WOOD)
	card_model = Kit.box(self, Vector3(0.38, 0.08, 0.22), CARD, ACCENT)
	card_model.material_override = Kit.mat(ACCENT, 2)
	for x in [-6, -5, -4]:
		Kit.solid_box(office, Vector3(0.9, 2, 0.7), Vector3(x, 1, -5), METAL)
	var ward := _building(CLINIC, "CLÍNICA", Color("28736b"))
	for x in [-5, 5]:
		Kit.solid_box(ward, Vector3(2.4, 0.62, 1.1), Vector3(x, 0.32, -3), Color("bcc5bc"))
		Kit.box(ward, Vector3(0.6, 0.16, 0.9), Vector3(x + 0.7, 0.72, -3), Color.WHITE)
		var cross := Vector3(x, 3.8, 6.25)
		for size: Vector3 in [Vector3(1.3, 0.34, 0.13), Vector3(0.34, 1.3, 0.13)]:
			Kit.box(ward, size, cross, GREEN).material_override = Kit.mat(GREEN, 2)
	var cinema := _building(CINEMA, "CINE RIO", Color("873e41"))
	cinema.add_child(film)
	Kit.box(film, Vector3(5.2, 2.9, 0.1), Vector3(-4.9, 2.6, -5.75), BLUE).material_override = Kit.mat(BLUE, 1)
	Night.light(film, Vector3(-4, 2, -5), BLUE, 9, 2.1)
	for s in [-1, 1]:
		for row in 3:
			for i in 4:
				var p := Vector3((3 + i * 1.1) * s, 0.47, row * 1.8 - 1.25)
				Kit.box(cinema, Vector3(0.86, 0.48, 0.8), p, Color("782239"))
				Kit.box(cinema, Vector3(0.86, 0.83, 0.18), p + Vector3(0, 0.39, 0.4), Color("a13346"))
	for p: Vector3 in [Vector3(-80, 0, 28), Vector3(-49, 0, 12), Vector3(-48, 0, -31), Vector3(-11, 0, 22), Vector3(-11, 0, -9)]:
		_house(p, 0, 11, 10)
	for p: Vector3 in [Vector3(-36, 0, 45), Vector3(-35, 0, 1), Vector3(-25, 0, -31), Vector3(12, 0, -59)]:
		_lamp(p, ACCENT)
	_truck(Vector3(-29, 0, -16), -0.64)
	var generator := Kit.body(self, POWER)
	Kit.solid_box(generator, Vector3(4, 2.3, 2), Vector3.UP * 1.15, Color("897337"))
	for i in 7:
		Kit.box(generator, Vector3(0.86, 0.07, 0.08), Vector3(-1.25, 0.6 + i * 0.16, 1.02), INK)
	Kit.solid_box(generator, Vector3(1.25, 2, 1), Vector3(4, 1, 0.5), METAL)
	_sign(generator, Vector3(0, 2.8, 0), "GERADOR", ACCENT)
	_sign(generator, Vector3(4.4, 2.3, 0), "FAROL", BLUE)
	Night.beacon(self, SWITCH, ACCENT)
	Night.beacon(self, RELAY, BLUE)
	add_child(power_light)
	Night.light(power_light, POWER + Vector3(2, 3, 2), GREEN, 13, 3)
	power_light.hide()


func _lab() -> void:
	var b := _building(LAB, "QUARENTENA  /  05", Color("697e83"))
	Kit.solid_box(b, Vector3(2.4, 1, 1.2), Vector3(3, 0.5, -2), INK)
	add_child(lab_lights)
	Night.light(lab_lights, SAMPLE + Vector3.UP * 1.1, RED, 16, 5)
	Night.light(lab_lights, LAB + Vector3(0, 3, 8), RED, 19, 4)
	lab_lights.hide()
	sample_model = Kit.cylinder(b, 0.21, 0.21, 0.53, Vector3(3, 1.35, -2), GREEN)
	sample_model.material_override = Kit.mat(GREEN, 3)
	for y in [1.07, 1.62]:
		Kit.cylinder(sample_model, 0.24, 0.24, 0.08, Vector3.UP * (y - 1.35), METAL)
	for i in 3:
		Kit.cylinder(b, 0.9, 0.9, 4, Vector3(-6, 2, 2.8 - i * 2.7), Color("28484f"))
		for y in [0.5, 3.6]:
			Kit.cylinder(b, 0.92, 0.92, 0.11, Vector3(-6, y, 2.8 - i * 2.7), BLUE).material_override = Kit.mat(BLUE, 1)
	_container(Vector3(50, 0, -82), 0, Color("824e47"))
	_container(Vector3(23, 0, -54), PI / 2, Color("57727d"))
	_container(Vector3(71, 0, -42), 0, Color("60685a"))
	_sign(self, GARAGE + Vector3(0, 4, -5), "GARAGEM", ACCENT, PI)
	for s in [-1, 1]:
		Kit.cylinder(self, 0.16, 0.16, 4.5, GARAGE + Vector3(5 * s, 2.25, -5), METAL)
	Kit.box(self, Vector3(11, 0.23, 10), GARAGE + Vector3.UP * 4.6, INK)
	Night.light(self, GARAGE + Vector3.UP * 4, ACCENT, 14, 2.5)
	for z in [-20, 12, 42]:
		_lamp(Vector3(89, 0, z), ACCENT)


func _forest() -> void:
	for i in 360:
		var p := Vector3(_rng.randf_range(-111, 110), 0, _rng.randf_range(-109, 108))
		if p.length() > 112 or (p.x < 0 and p.x > -90 and p.z > -55 and p.z < 94):
			continue
		if p.distance_to(PAD) < 24 or p.distance_to(TOWER) < 6 or p.distance_to(LAB) < 25 or p.distance_to(CINEMA) < 18:
			continue
		if p.distance_to(Vector3(18, 0, 24)) < 18 or p.distance_to(Vector3(15, 0, 62)) < 14:
			continue
		if absf(p.x - 83) < 10 and p.z < 52 or p.z < -46 and p.x > 30:
			continue
		var clear := true
		for route: Array in [ROAD_PATH, TRAIL, VILLAGE]:
			for j in range(1, route.size()):
				if Geometry3D.get_closest_point_to_segment(p, route[j - 1], route[j]).distance_to(p) < 6:
					clear = false
		if clear:
			var h := _rng.randf_range(5, 10)
			if p.distance_to(BELFRY) < 7 or p.distance_to(RUIN) < 7:
				continue
			var tree := Kit.body(self, p)
			Kit.solid_box(tree, Vector3(0.55, h, 0.55), Vector3.UP * h / 2, WOOD)
			for j in 2:
				Kit.cylinder(tree, 0.18, 2.6 - j * 0.6, h * 0.65, Vector3.UP * h * (0.7 + j * 0.3), Color("234a3c") if j else Color("1d4035"), Vector3.ZERO, 6)
	for s in [-1, 1]:
		for i in 5:
			for j in 3:
				var p := Vector3(12 + s * (4 + j * 3), 0, 14 + i * 5)
				var grave := Kit.body(self, p, _rng.randf_range(-0.15, 0.15))
				Kit.solid_box(grave, Vector3(1.05, 1.23, 0.43), Vector3.UP * 0.615, CONCRETE)
				Kit.box(grave, Vector3(0.65, 0.11, 0.5), Vector3.UP * 0.85, INK)
				Kit.box(grave, Vector3(0.12, 0.7, 0.5), Vector3.UP * 0.73, INK)
		_lamp(Vector3(12 + 3 * s, 0, 38), GREEN)
	for p: Vector3 in [Vector3(61, 0, -5), Vector3(60, 0, 25), Vector3(26, 0, 55), Vector3(66, 0, 59), Vector3(19, 0, 82)]:
		_container(p, PI / 2, Color("4b5d5d"))
	road_tree.position = Vector3(77, 0, 5)
	add_child(road_tree)
	Kit.cylinder(road_tree, 0.29, 0.54, 11, Vector3.UP * 5.5, WOOD)
	Kit.cylinder(road_tree, 0.1, 2, 5, Vector3.UP * 10, Color("203d32"))


func _cemetery_gate() -> void:
	var stone := Color("737679")
	var trim := Color("aaac9f")
	var slate := Color("293742")
	var tower := Kit.body(self, BELFRY, -0.77)
	for s: int in [-1, 1]:
		var foot := Vector3.RIGHT * (2.65 * s)
		Kit.solid_box(tower, Vector3(1.2, 7.8, 1.7), foot + Vector3.UP * 3.9, stone)
		for y: float in [0.35, 3.75, 7.46]:
			Kit.box(tower, Vector3(1.48, 0.36, 2), foot + Vector3.UP * y, trim)
		for face in [-1, 1]:
			Kit.box(tower, Vector3(0.48, 2.24, 0.08), foot + Vector3(0, 2.1, face * 0.86), slate)
			Night.beacon(tower, foot + Vector3(0, 2.95, face * 0.97), ACCENT)
			Kit.box(tower, Vector3(0.2, 1.65, 0.23), Vector3(1.52 * s, 7.1, 0.54 * face), WOOD, Vector3(0, 0, s * 0.78))
	Kit.solid_box(tower, Vector3(6.75, 0.58, 2.14), Vector3.UP * 7.94, trim)
	Kit.box(tower, Vector3(7.1, 0.28, 2.5), Vector3.UP * 8.3, slate)
	var roof := Node3D.new()
	tower.add_child(roof)
	roof.scale.z = 0.38
	Kit.cylinder(roof, 0.23, 4.78, 2.5, Vector3.UP * 9.68, slate, Vector3.UP * PI / 4, 4)
	Kit.box(tower, Vector3(0.18, 1.95, 0.18), Vector3.UP * 11.45, trim)
	Kit.box(tower, Vector3(1.16, 0.18, 0.18), Vector3.UP * 11.81, trim)
	bell = CemeteryBell.new()
	bell.position = Vector3.UP * 7.6
	tower.add_child(bell)
	for face in [-1, 1]:
		Night.light(tower, Vector3(0, 5, face * 2.8), ACCENT, 10, 2.35)
	# O jogador pode quebrar a linha de visão no muro e mirar no sino a oeste.
	var wall := Kit.body(self, RUIN)
	Kit.solid_box(wall, Vector3(8, 3.25, 0.8), Vector3.UP * 1.625, stone)
	for i in 5:
		Kit.box(wall, Vector3(1.57, 0.23, 1.04), Vector3((i - 2) * 1.6, 3.35, 0), trim)
	for s in [-1, 1]:
		Kit.solid_box(wall, Vector3(1.04, 3.84, 1.18), Vector3(s * 4, 1.92, 0), stone)
		Kit.box(wall, Vector3(1.32, 0.34, 1.49), Vector3(s * 4, 3.88, 0), trim)
		Night.beacon(wall, Vector3(s * 4, 4.14, 0), GREEN)
	_sign(wall, Vector3(0, 2.35, -0.48), "CEMITÉRIO", Color("fff3c5"), PI)
	Night.light(wall, Vector3(0, 3.6, -1.5), GREEN, 8, 1.45)


func _helipad() -> void:
	Kit.cylinder(self, 11, 11, 0.09, PAD, ROAD, Vector3.ZERO, 32)
	for i in 16:
		var a := TAU * i / 16.0
		var out := Vector3(sin(a), 0, cos(a))
		Kit.box(self, Vector3(3, 0.025, 0.23), PAD + out * 8 + Vector3.UP * 0.06, Color.WHITE, Vector3.UP * a)
		Night.beacon(self, PAD + out * 10 + Vector3.UP * 0.18, GREEN)
	for x in [-2, 2]:
		Kit.box(self, Vector3(0.7, 0.025, 7), PAD + Vector3(x, 0.06, 0), Color.WHITE)
	Kit.box(self, Vector3(4, 0.025, 0.75), PAD + Vector3.UP * 0.06, Color.WHITE)
	var radio := Kit.body(self, RADIO - Vector3.UP * 1.2)
	Kit.solid_box(radio, Vector3(1.3, 1.3, 1), Vector3.UP * 0.65, INK)
	Night.beacon(radio, Vector3(0, 1.35, 0), GREEN)
	Kit.cylinder(radio, 0.04, 0.04, 2.3, Vector3(-0.6, 2.1, 0), METAL)
	_lamp(PAD + Vector3(-11, 0, 3), GREEN)
	for x in [-6, 6]:
		_sandbags(PAD + Vector3(x, 0, -11), 0, 5)
	_grass(Vector2(PAD.x, PAD.z), 12, Color("658855"))
