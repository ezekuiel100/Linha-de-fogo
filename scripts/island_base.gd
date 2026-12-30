extends Node3D
## Instalações da ilha. As coordenadas locais partem do chão da praça central.

const ORIGIN := Vector3(122, 4, 0)
const START := Vector3(0, 0, 13)
const TABLE := Vector3(0, 0, -2)
const STORE := Vector3(-18, 0, -2)
const RECORDS := Vector3(18, 0, -2)
const PORT := Vector3(-58, 0, 12)
const PAD := Vector3(-26, 0, 30)
const GARAGE := Vector3(20, 0, 29)
const STRIP := Vector3(41, 0, 12)
## Saída leste, que leva ao campo de instrução.
const GATE := Vector3(62, 0, 26)
const ASPHALT := Color("393f41")
const STEEL := Color("27353a")
const WALL := Color("b7b49b")
const GLASS := Color("255061")
const GOLD := Color("f6b63e")
const WHITE := Color("eee9d5")
const OLIVE := Color("545e49")

var heli := Airframe.new()
var jet := PlaneBody.new(Color("637780"), GOLD)
var boat: PatrolVehicle
var garage: Dictionary[PatrolVehicle.Kind, PatrolVehicle] = {}
var radar := Node3D.new()
var team := Node3D.new()
var _ground: StaticBody3D


func _ready() -> void:
	_ground = Kit.body(self, Vector3.ZERO)
	Kit.solid_box(_ground, Vector3(124, 7, 196), Vector3(0, -3.5, 0), Color("777e56"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 18
	for side: int in [-1, 1]:
		# Muretas e limites para o jogador não pular no mar.
		for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var at := axis * side * (61.6 if axis.x else 97.6)
			var gate := axis.x and side > 0
			if gate:
				# O muro se abre para o aterro do campo de instrução.
				for ends: Vector2 in [Vector2(-98, GATE.z - TrainingField.ROAD), Vector2(GATE.z + TrainingField.ROAD, 98)]:
					_edge(at + Vector3.BACK * (ends.x + ends.y) / 2.0, Vector3(0.65, 0.85, ends.y - ends.x))
			else:
				_edge(at, Vector3(0.65, 0.85, 196) if axis.x else Vector3(124, 0.85, 0.65))
			for i in range(-88, 90, 7):
				if axis.x and side < 0 and abs(i - PORT.z) < 10 or gate and abs(i - GATE.z) < 12:
					continue
				var coast := at + axis * 2 + axis.cross(Vector3.UP) * i * (1.0 if axis.x else 0.65)
				Kit.rock(self, coast + Vector3.DOWN * 3, Vector3(6, rng.randf_range(2, 4), 6), Color("747067"), rng)
	_paint(0, 14, 72, 56, Color("898b82"))
	_paint(-12, 12, 100, 8, ASPHALT, 0.033)
	_paint(0, 29, 9, 26, ASPHALT, 0.033)
	for x in range(-60, 38, 5):
		if x != 0:
			_paint(x, 12, 2.8, 0.14, WHITE, 0.05)
	for z in [8.45, 15.55]:
		_paint(-12, z, 100, 0.12, GOLD, 0.05)
	for z in range(19, 42, 5):
		_paint(0, z, 0.14, 2.8, WHITE, 0.05)
	for x in [-4.1, 4.1]:
		_paint(x, 29, 0.12, 26, GOLD, 0.05)
	for z in range(9, 16):
		_paint(0, z, 4, 0.46, WHITE, 0.055)
	_pavilion(TABLE, "01    /    OPERAÇÕES", GOLD)
	_pavilion(STORE, "02    /    ARSENAL", Color("8fc7bd"))
	_pavilion(RECORDS, "03    /    ALOJAMENTO", WHITE)
	_map_table()
	for i in 4:
		_crate(STORE + Vector3(-3.6 + i * 1.25, 0, -1.7))
		Kit.box(self, Vector3(0.7, 1.9, 0.8), RECORDS + Vector3(-3.4 + i * 0.8, 0.95, -2.9), OLIVE)
	for station in [STORE, RECORDS]:
		Kit.solid_box(_ground, Vector3(4, 1, 1), station + Vector3.UP * 0.5, STEEL)
		Kit.box(self, Vector3(4.1, 0.08, 1.1), station + Vector3.UP, WALL)
		_crew(station + Vector3(0, 0, -1), Crew.BLUE, Crew.Pose.TYPE, PI)
	_aviation()
	_motor_pool()
	_port()
	_scenery(rng)
	add_child(team)


func _edge(at: Vector3, span: Vector3) -> void:
	Kit.solid_box(_ground, span, at + Vector3.UP * 0.4, WALL)
	var limit := Kit.body(self, at)
	limit.collision_layer = Game.LAYER_LIMIT
	var edge := BoxShape3D.new()
	edge.size = span + Vector3.UP * 6
	Kit.collider(limit, edge, Vector3.ZERO)


func _paint(x: float, z: float, w: float, d: float, color: Color, y := 0.02) -> void:
	Kit.box(self, Vector3(w, 0.015, d), Vector3(x, y, z), color)


func _pavilion(at: Vector3, title: String, accent: Color) -> void:
	Kit.solid_box(_ground, Vector3(14, 4.8, 0.4), at + Vector3(0, 2.4, -4), WALL)
	Kit.box(self, Vector3(13, 1.45, 0.1), at + Vector3(0, 2.4, -3.78), GLASS)
	for x in [-6.8, 6.8]:
		Kit.solid_box(_ground, Vector3(0.4, 4.8, 6), at + Vector3(x, 2.4, -1), WALL)
		Kit.solid_box(_ground, Vector3(0.32, 4.8, 0.32), at + Vector3(x, 2.4, 4), STEEL)
		Kit.box(self, Vector3(0.35, 0.8, 0.35), at + Vector3(x, 1.1, 4), accent)
	Kit.box(self, Vector3(15, 0.55, 10), at + Vector3(0, 4.8, 0), STEEL)
	Kit.box(self, Vector3(14.9, 0.16, 0.1), at + Vector3(0, 4.85, 5), accent)
	add_child(BaseInterior.sign_board(title, at + Vector3(0, 4.03, 4.95), 0, 1.05, accent))


func _map_table() -> void:
	Kit.solid_box(_ground, Vector3(3.6, 1, 2.2), TABLE + Vector3.UP * 0.5, STEEL)
	Kit.box(self, Vector3(3.7, 0.08, 2.3), TABLE + Vector3.UP, GOLD)
	Kit.box(self, Vector3(3.5, 0.05, 2.1), TABLE + Vector3.UP * 1.05, GLASS)
	for i in range(-4, 5):
		Kit.box(self, Vector3(0.008, 0.01, 2), TABLE + Vector3(i * 0.4, 1.08, 0), WALL)
	for i in range(-2, 3):
		Kit.box(self, Vector3(3.4, 0.01, 0.008), TABLE + Vector3(0, 1.08, i * 0.4), WALL)
	for land in OpsMap.LANDS:
		var outline := PackedVector2Array()
		for point: Vector2 in land.outline:
			outline.append((point - OpsMap.SIZE / 2) * 0.034)
		Kit.slab(self, outline, 0.04, TABLE + Vector3.UP * 1.11, land.color)
	for point in OpsMap.PLACES:
		var p := TABLE + Vector3((point.x - 50) * 0.034, 1.13, (point.y - 30) * 0.034)
		Kit.cylinder(self, 0.012, 0.012, 0.22, p + Vector3.UP * 0.11, WHITE)
		Kit.box(self, Vector3.ONE * 0.085, p + Vector3.UP * 0.22, GOLD, Vector3(PI / 4, 0, PI / 4))
	_crew(TABLE + Vector3(-2.5, 0, 0), Crew.KHAKI, Crew.Pose.WATCH, -PI / 2)


func _aviation() -> void:
	_paint(49, 0, 22, 184, ASPHALT)
	for z in range(-85, 90, 10):
		_paint(49, z, 0.35, 5, WHITE, 0.05)
		for x in [38, 60]:
			Kit.box(self, Vector3(0.35, 0.2, 0.35), Vector3(x, 0.1, z), GOLD)
	for z in [-88, 88]:
		for x in range(40, 60, 2):
			_paint(x, z, 1, 6, WHITE, 0.05)
	jet.position = STRIP + Vector3(8, PlaneBody.STANCE, 0)
	add_child(jet)
	jet.burn(0)
	var fuselage := BoxShape3D.new()
	fuselage.size = Vector3(2, 2, 10)
	Kit.collider(_ground, fuselage, STRIP + Vector3(8, 1, 0))
	_crew(STRIP + Vector3(0, 0, -1.8), Crew.YELLOW, Crew.Pose.SIGNAL)
	add_child(BaseInterior.sign_board("06    /    PISTA", STRIP + Vector3(-4, 2.8, -4), -PI / 2, 0.8))
	Kit.solid_box(_ground, Vector3(0.14, 2.8, 0.14), STRIP + Vector3(-4, 1.4, -4), STEEL)
	# Travessia da pista até o campo de instrução
	for x in range(39, 61, 2):
		_paint(x, GATE.z, 1, 4, WHITE, 0.055)
	add_child(BaseInterior.sign_board("08    /    INSTRUÇÃO", Vector3(36, 2.8, GATE.z - 4.5), -PI / 2, 0.8))
	Kit.solid_box(_ground, Vector3(0.14, 2.8, 0.14), Vector3(36, 1.4, GATE.z - 4.5), STEEL)
	Kit.cylinder(self, 10, 10, 0.06, PAD, ASPHALT, Vector3.ZERO, 48)
	Kit.cylinder(self, 8.6, 8.6, 0.075, PAD, WHITE, Vector3.ZERO, 48)
	Kit.cylinder(self, 8.3, 8.3, 0.09, PAD, ASPHALT, Vector3.ZERO, 48)
	for x in [-2, 2]:
		_paint(PAD.x + x, PAD.z, 0.8, 6, GOLD, 0.06)
	_paint(PAD.x, PAD.z, 4, 0.8, GOLD, 0.06)
	heli.position = PAD + Vector3.UP * 0.08
	add_child(heli)
	var hull := BoxShape3D.new()
	hull.size = Vector3(2.2, 2.6, 5.6)
	Kit.collider(_ground, hull, PAD + Vector3(0, 1.3, -0.9))
	_crew(PAD + Vector3(7, 0, -5), Crew.YELLOW, Crew.Pose.SIGNAL)
	add_child(BaseInterior.sign_board("07    /    HELIPONTO", PAD + Vector3(9, 2.8, -7), PI, 0.8))
	Kit.solid_box(_ground, Vector3(0.14, 2.8, 0.14), PAD + Vector3(9, 1.4, -7), STEEL)


func _motor_pool() -> void:
	Kit.box(self, Vector3(23, 0.45, 12), GARAGE + Vector3(0, 5, 1), OLIVE)
	for x in [-11, -4, 4, 11]:
		for z in [-4, 6]:
			Kit.solid_box(_ground, Vector3(0.4, 5, 0.4), GARAGE + Vector3(x, 2.5, z), STEEL)
	add_child(BaseInterior.sign_board("04    /    GARAGEM", GARAGE + Vector3(0, 4.45, -5), PI, 1.1))
	garage[PatrolVehicle.Kind.TRUCK] = _park(PatrolVehicle.Kind.TRUCK, GARAGE)
	garage[PatrolVehicle.Kind.JEEP] = _park(PatrolVehicle.Kind.JEEP, GARAGE + Vector3(-7, 0, 0))
	garage[PatrolVehicle.Kind.APC] = _park(PatrolVehicle.Kind.APC, GARAGE + Vector3(7, 0, 0))
	_crew(GARAGE + Vector3(-8.6, 0, -1), Crew.GREEN, Crew.Pose.KNEEL, -PI / 2)


func _port() -> void:
	boat = _park(PatrolVehicle.Kind.BOAT, PORT + Vector3(-7, -3.8, 0))
	for z in [-3, 3]:
		Kit.solid_box(_ground, Vector3(0.4, 4, 0.4), PORT + Vector3(0, 2, z), STEEL)
	add_child(BaseInterior.sign_board("05    /    PORTO", PORT + Vector3(0, 3.6, 0), PI / 2, 0.9))
	for i in 5:
		_crate(PORT + Vector3(1.4 * i, 0, -5))
	_crew(PORT + Vector3(0, 0, 2), Crew.BLUE, Crew.Pose.GUARD, -PI / 2)


func _park(kind: PatrolVehicle.Kind, at: Vector3) -> PatrolVehicle:
	var v := PatrolVehicle.new()
	v.position = at
	v.kind = kind
	# Um tiro perdido do campo de instrução não tira o veículo da missão.
	v.safe = true
	add_child(v)
	v.set_physics_process(false)
	v.remove_from_group("armor")
	return v


static func soldier(role: int, gear := "") -> SoldierBody:
	var body := SoldierBody.ally(SquadMember.KINDS[role])
	if not gear.is_empty():
		body.equip_squad(gear, role == SquadMember.Role.MEDIC)
	return body


func _crate(at: Vector3) -> void:
	Kit.solid_box(_ground, Vector3(1.2, 0.9, 1), at + Vector3.UP * 0.45, OLIVE)
	for x in [-0.44, 0.44]:
		Kit.box(self, Vector3(0.09, 0.93, 1.03), at + Vector3(x, 0.45, 0), STEEL)


func _crew(at: Vector3, color: Color, pose: Crew.Pose, yaw := 0.0) -> Crew:
	var c := Crew.new(color, pose)
	c.position = at
	c.rotation.y = yaw
	add_child(c)
	return c


func _scenery(rng: RandomNumberGenerator) -> void:
	var tower := Vector3(27, 0, -22)
	Kit.solid_box(_ground, Vector3(6, 17, 6), tower + Vector3.UP * 8.5, WALL)
	for h in [16, 20]:
		Kit.box(self, Vector3(10, 0.65, 10), tower + Vector3.UP * h, STEEL)
	Kit.box(self, Vector3(9, 3.6, 9), tower + Vector3.UP * 18, GLASS)
	radar.position = tower + Vector3.UP * 21
	add_child(radar)
	Kit.cylinder(radar, 0.25, 0.35, 3, Vector3.UP, STEEL)
	Kit.box(radar, Vector3(6, 1.5, 0.4), Vector3.UP * 2.7, WHITE, Vector3(-0.3, 0, 0))
	for i in 3:
		var hut := Vector3(-34 + i * 20, 0, -33)
		Kit.solid_box(_ground, Vector3(16, 6, 20), hut + Vector3.UP * 3, WALL)
		Kit.box(self, Vector3(17, 0.6, 21), hut + Vector3.UP * 6, OLIVE)
		Kit.box(self, Vector3(10, 5, 0.1), hut + Vector3(0, 2.5, 10), STEEL)
		add_child(BaseInterior.sign_board("H  /  0%d" % (i + 1), hut + Vector3(0, 4, 10.2), 0, 1.1))
	for i in 48:
		var at := Vector3(rng.randf_range(-58, 32), 0, rng.randf_range(51, 94) * (-1 if i % 2 else 1))
		var h := rng.randf_range(4, 9)
		Kit.solid_box(_ground, Vector3(0.5, h, 0.5), at + Vector3.UP * h * 0.5, Color("594e3d"))
		Kit.cylinder(self, 0.45, 3.2, h, at + Vector3.UP * h, OLIVE.lightened(rng.randf() * 0.15))
	for x in [-32, -9, 9, 32]:
		Kit.solid_box(_ground, Vector3(0.18, 6, 0.18), Vector3(x, 3, 5), STEEL)
		Kit.box(self, Vector3(0.6, 0.2, 1.5), Vector3(x, 6, 5.6), WHITE)
	var guard := _crew(Vector3(-28, 0, 6), Crew.KHAKI, Crew.Pose.GUARD)
	guard.walk([to_global(Vector3(28, 0, 6)), to_global(Vector3(-28, 0, 6))], true)
	var porter := _crew(Vector3(-54, 0, 17), Crew.GREEN, Crew.Pose.CARRY)
	porter.walk([to_global(Vector3(-8, 0, 17)), to_global(Vector3(-54, 0, 17))], true)


func _process(delta: float) -> void:
	radar.rotation.y += delta
	heli.spin(delta, 0.3)
