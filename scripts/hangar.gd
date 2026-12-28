class_name Hangar
extends Node3D
## Hangar do porta-aviões: um exemplar de cada veículo, desligado, com a ficha técnica.

const F := BaseInterior.FLOOR
## Número mais alto de cada barra da ficha.
const TOP_SPEED := 700.0
const TOP_HEALTH := 1000.0

const KIND := PatrolVehicle.Kind
## `kind` vale para os veículos leves; `at` é (x, z).
const SHOW: Array[Dictionary] = [
	{"id": "tank", "name": "Tanque", "at": Vector2(9.4, 71.5), "yaw": 1.42, "where": "Planície",
		"arms": "Canhão e metralhadora",
		"about": "Rompe a linha inimiga e derruba árvores e cercas. A blindagem é forte na frente e fraca atrás."},
	{"id": "chopper", "name": "Helicóptero", "at": Vector2(-8.4, 67.5), "yaw": -0.35, "where": "Selva",
		"arms": "Metralhadora, 12 foguetes e iscas",
		"about": "Ataca de cima e leva a equipe para casa. Solte iscas ou desça atrás das árvores contra os mísseis."},
	{"id": "jet", "name": "Caça", "at": Vector2(-8.2, 87.5), "yaw": -0.12, "where": "Mar",
		"arms": "Canhão, 4 mísseis guiados e iscas",
		"about": "Decola da catapulta e pousa no cabo. Devagar, faz curvas mais fechadas."},
	{"id": "patrol", "kind": KIND.JEEP, "name": "Jipe militar", "at": Vector2(10.2, 64.2), "yaw": 1.2, "where": "Planície",
		"arms": "Metralhadora", "about": "Rápido e armado, bom para flanquear. Balas furam a lataria."},
	{"id": "patrol", "kind": KIND.BIKE, "name": "Moto", "at": Vector2(9.0, 59.4), "yaw": 1.1, "where": "Planície",
		"arms": "Nenhum", "about": "O veículo terrestre mais rápido, com pouca proteção."},
	{"id": "patrol", "kind": KIND.DRONE, "name": "Drone", "at": Vector2(9.0, 55.0), "yaw": 1.2, "lift": 0.86, "where": "Planície",
		"arms": "Nenhum", "about": "Marca inimigos a até 155 m enquanto o operador fica na base."},
	{"id": "patrol", "kind": KIND.TRUCK, "name": "Caminhão", "at": Vector2(-9.6, 52.6), "yaw": -1.35, "where": "Planície",
		"arms": "Nenhum", "about": "Leva até três companheiros do esquadrão."},
	{"id": "patrol", "kind": KIND.APC, "name": "Blindado", "at": Vector2(-9.6, 46.6), "yaw": -1.35, "where": "Planície",
		"arms": "Metralhadora", "about": "Leva até três companheiros e resiste a armas leves."},
	{"id": "patrol", "kind": KIND.BOAT, "name": "Lancha", "at": Vector2(-9.2, 40.0), "yaw": -1.35, "lift": 0.75, "where": "Selva",
		"arms": "Metralhadora", "about": "Percorre o rio da selva. Siga as curvas para não encalhar."},
]

## Um item por veículo, na ordem de SHOW: {info, node, pos}
var exhibits: Array[Dictionary] = []


func _ready() -> void:
	_build_room()
	for info in SHOW:
		_park(info)


## Velocidade em km/h e resistência, tiradas do próprio veículo.
static func numbers(info: Dictionary) -> Vector2:
	match info.id:
		"tank": return Vector2(Tank.SPEED * 3.6, 1000)
		"chopper": return Vector2(Chopper.SPEED * 3.6, 800)
		"jet": return Vector2(Jet.FAST * 3.6, 650)
	return Vector2(PatrolVehicle.SPEEDS[info.kind] * 3.6, PatrolVehicle.HP[info.kind])


static func controls(info: Dictionary) -> String:
	match info.id:
		"tank": return MissionList.IN_TANK
		"chopper": return MissionList.IN_CHOPPER
		"jet": return MissionList.IN_JET
	if info.kind == KIND.DRONE:
		return Settings.hint("{move}  voar      {jump}  subir      {crouch}  descer\n{camera}  câmera externa      {interact}  devolver o controle")
	var fire := "{fire}  metralhadora      " if info.arms != "Nenhum" else ""
	return Settings.hint("{move}  dirigir      Mouse  olhar      %s\n{camera}  câmera externa      {interact}  entrar e sair" % fire)


func _park(info: Dictionary) -> void:
	var v: Vehicle
	match info.id:
		"tank": v = Tank.new()
		"chopper": v = Chopper.new()
		"jet": v = Jet.new()
		_:
			v = PatrolVehicle.new()
			v.kind = info.kind
	v.team = Armor.Team.PLAYER
	v.position = Vector3(info.at.x, F + info.get("lift", 0.0), info.at.y)
	v.rotation.y = info.yaw
	add_child(v)
	# Peça de exposição: não anda, não atira, não faz barulho nem conta como alvo.
	v.set_physics_process(false)
	v.remove_from_group("armor")
	for sound: AudioStreamPlayer3D in v.find_children("*", "AudioStreamPlayer3D", true, false):
		sound.stop()
	if v is Jet:
		v._body.burn(0.0)
	var inward := -signf(info.at.x)
	exhibits.append({"info": info, "node": v, "pos": Vector3(inward * -4.6, F + 1.2, info.at.y)})
	var post := Vector3(inward * -4.35, F, info.at.y - 1.9)
	Kit.box(self, Vector3(0.08, 1.0, 0.08), post + Vector3(0, 0.5, 0), BaseInterior.STEEL)
	add_child(BaseInterior.sign_board(info.name.to_upper(), post + Vector3(0, 1.15, 0), inward * PI / 2.0, 0.3))


func _lamp(at: Vector3) -> void:
	var glow := Color(1.0, 0.95, 0.85)
	Kit.cylinder(self, 0.25, 0.6, 0.35, at, BaseInterior.STEEL, Vector3.ZERO, 9)
	Kit.cylinder(self, 0.5, 0.5, 0.05, at - Vector3(0, 0.19, 0), glow, Vector3.ZERO, 9).material_override = Kit.mat(glow, 2.5)
	World.Night.light(self, at - Vector3(0, 0.8, 0), glow, 17.0, 3.0)


func _build_room() -> void:
	var area := BaseInterior.HANGAR
	var body := Kit.body(self, Vector3.ZERO)
	for x: float in [-3.9, 3.9]:
		Kit.box(self, Vector3(0.14, 0.02, 64), Vector3(x, F + 0.015, 67), BaseInterior.AMBER)
	# Cavernas e vigas do casco, menos no vão do elevador
	var hole := BaseCarrier.LIFT
	for i in 10:
		var z := area.position.y + 3.0 + i * 6.8
		var cut := z > hole.position.y - 0.4 and z < hole.end.y + 0.4
		var right := hole.position.x if cut else area.end.x
		Kit.box(self, Vector3(right - area.position.x, 0.45, 0.35), Vector3((right + area.position.x) / 2.0, BaseInterior.ROOF - 0.22, z), BaseInterior.PAINT.darkened(0.25))
		for x: float in [area.position.x + 0.3, area.end.x - 0.3]:
			Kit.box(self, Vector3(0.35, BaseInterior.ROOF - F, 0.35), Vector3(x, (BaseInterior.ROOF + F) / 2.0, z), BaseInterior.PAINT.darkened(0.18))
	for z: float in [41.0, 54.0, 67.0, 80.0]:
		for x: float in [-7.5, 7.5]:
			_lamp(Vector3(x, BaseInterior.ROOF - 0.6, z))
	_lamp(Vector3(-7.5, BaseInterior.ROOF - 0.6, 93.0))
	add_child(BaseInterior.sign_board("HANGAR", Vector3(0, F + 6.6, 34.25), 0.0, 1.5))
	add_child(BaseInterior.sign_board("▼  CORREDOR", Vector3(0, F + 3.4, 34.25), 0.0, 0.5))
	# Mesa do drone e berço da lancha
	Kit.solid_box(body, Vector3(1.9, 0.8, 1.9), Vector3(9.0, F + 0.4, 55.0), BaseInterior.STEEL)
	for s: float in [-1.2, 1.4]:
		Kit.solid_box(body, Vector3(0.3, 0.75, 2.2), Vector3(-9.2 + s, F + 0.3, 40.0), BaseInterior.WOOD, Vector3(0, 0.22, 0))
	# Oficina: motor em manutenção, ferramentas e carga
	Kit.solid_box(body, Vector3(2.8, 0.12, 1.2), Vector3(10.6, F + 0.75, 46.5), BaseInterior.STEEL)
	Kit.cylinder(self, 0.45, 0.5, 2.2, Vector3(10.6, F + 1.35, 46.5), Color("7d868b"), Vector3(0, 0, PI / 2.0), 12)
	Kit.cylinder(self, 0.36, 0.36, 2.4, Vector3(10.6, F + 1.35, 46.5), Color("20262a"), Vector3(0, 0, PI / 2.0), 12)
	for x: float in [9.6, 11.6]:
		Kit.box(self, Vector3(0.12, 0.8, 1.0), Vector3(x, F + 0.38, 46.5), BaseInterior.STEEL)
	Kit.solid_box(body, Vector3(1.1, 1.0, 0.6), Vector3(13.6, F + 0.5, 48.6), Color("b33a2c"))
	for i in 4:
		Kit.box(self, Vector3(1.0, 0.03, 0.62), Vector3(13.6, F + 0.2 + i * 0.22, 48.6), Color("7d2820"))
	for spot: Array in [[Vector3(12.8, 0.6, 37.2), 1.2], [Vector3(11.4, 0.5, 36.4), 1.0], [Vector3(12.9, 1.65, 37.1), 0.9], [Vector3(12.9, 0.55, 39.0), 1.1], [Vector3(-13.2, 0.5, 78.0), 1.0], [Vector3(-13.3, 0.45, 79.4), 0.9]]:
		Kit.solid_box(body, Vector3.ONE * spot[1], Vector3(0, F, 0) + spot[0], Color("6d6248").lightened(spot[1] * 0.1))
		Kit.box(self, Vector3(1.02, 0.12, 1.02) * spot[1], Vector3(0, F, 0) + spot[0], Color("48412f"))
	for i in 5:
		Kit.cylinder(self, 0.3, 0.3, 0.9, Vector3(13.7, F + 0.45, 41.2 + i * 0.68), [Color("35679c"), Color("b33a2c")][i % 2], Vector3.ZERO, 10)
	_crew(Vector3(10.2, F, 47.6), 0.0, Crew.GREEN, Crew.Pose.WORK)
	_crew(Vector3(-5.6, F, 71.6), 1.2, Crew.GREEN, Crew.Pose.KNEEL)
	_crew(Vector3(6.1, F, 74.4), -1.9, Crew.PURPLE, Crew.Pose.STAND)
	_crew(Vector3(-6.0, F, 80.0), PI, Crew.YELLOW, Crew.Pose.WATCH)
	var porter := _crew(Vector3(0.9, F, 38), 0.0, Crew.BLUE, Crew.Pose.CARRY)
	porter.walk([Vector3(1.6, F, 78), Vector3(-1.6, F, 78), Vector3(-1.6, F, 37), Vector3(1.6, F, 37)], true)
	var guard := _crew(Vector3(-2.6, F, 60), 0.0, Crew.KHAKI, Crew.Pose.GUARD)
	guard.walk([Vector3(-2.8, F, 96), Vector3(-2.8, F, 40)], true)
	guard.pace = 1.0


func _crew(at: Vector3, yaw: float, vest: Color, pose: Crew.Pose) -> Crew:
	var c := Crew.new(vest, pose)
	c.position = at
	c.rotation.y = yaw
	add_child(c)
	return c
