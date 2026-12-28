class_name AtGun
extends Armor
## Canhão antitanque: não anda e cai com um tiro de tanque ou uma granada.
## Quem o opera são dois soldados; sem eles, para de mirar e de atirar.

## Lugar do artilheiro e do municiador, atrás do escudo e em relação à torre.
const SEATS: Array[Vector3] = [Vector3(-0.95, 0, 1.1), Vector3(0.95, 0, 1.4)]
## Ritmo da recarga conforme quantos estão no posto.
const RELOAD_PACE: Array[float] = [0.0, 0.6, 1.0]

## Guarnição viva. O primeiro é o artilheiro; se ele cai, o municiador assume.
var crew: Array[Enemy] = []

var _shape: CollisionShape3D


func _ready() -> void:
	max_health = 75.0
	directional = false
	soft = true
	reload_time = 4.2
	shell_damage = 90.0
	turn_rate = 0.55
	super()


## Põe o soldado na guarnição, já no posto. Chamar antes de ele entrar na cena.
func enlist(e: Enemy) -> void:
	crew.append(e)
	e.post = self
	e.manning = true
	e.position = seat(e)
	e.rotation.y = turret.global_rotation.y
	e.died.connect(func(_e: Enemy) -> void: crew.erase(e))


func is_gunner(e: Enemy) -> bool:
	return crew.front() == e


func seat(e: Enemy) -> Vector3:
	var at := turret.global_transform * SEATS[clampi(crew.find(e), 0, SEATS.size() - 1)]
	at.y = global_position.y
	return at


func hands() -> int:
	return crew.reduce(func(n: int, e: Enemy) -> int: return n + int(e.manning), 0)


func manned() -> bool:
	return hands() > 0


func spots_infantry() -> bool:
	return crew.any(func(e: Enemy) -> bool: return e.manning and e.state == Enemy.State.COMBAT and e.sees_player())


func fire() -> bool:
	return manned() and super()


func _physics_process(delta: float) -> void:
	if reload_left > 0.0:
		reload_left += delta * (1.0 - RELOAD_PACE[mini(hands(), 2)])
	if not manned():
		# O cano baixa: de longe se vê que não há ninguém ali.
		aim_point = gun.global_position - turret.global_basis.z * 20.0 + Vector3.DOWN * 6.0
	super(delta)
	# O escudo acompanha a torre, para não cobrir a guarnição pelas costas.
	_shape.rotation.y = turret.rotation.y


func _build() -> void:
	var paint := Color(0.38, 0.39, 0.33)
	var dark := Color(0.2, 0.21, 0.2)
	turret.position = Vector3(0, 0.55, 0)
	for s: float in [-1.0, 1.0]:
		Kit.cylinder(turret, 0.5, 0.5, 0.18, Vector3(s * 0.95, -0.05, 0.1), dark, Vector3(0, 0, PI / 2.0), 10)
		Kit.box(turret, Vector3(0.14, 0.14, 2.8), Vector3(s * 0.55, -0.25, 1.5), paint, Vector3(0.12, s * 0.22, 0))
		Kit.box(turret, Vector3(0.95, 1.05, 0.08), Vector3(s * 0.62, 0.55, -0.4), paint, Vector3(-0.18, s * -0.25, 0))
	Kit.box(turret, Vector3(1.8, 0.16, 0.3), Vector3(0, 0, 0.1), dark)
	gun.position = Vector3(0, 0.6, -0.2)
	Kit.box(gun, Vector3(0.3, 0.3, 1.1), Vector3(0, 0, 0.3), dark)
	Kit.cylinder(gun, 0.07, 0.09, 3.0, Vector3(0, 0, -1.6), paint, Vector3(-PI / 2.0, 0, 0), 8)
	Kit.box(gun, Vector3(0.24, 0.18, 0.3), Vector3(0, 0, -3.1), dark)
	muzzle.position = Vector3(0, 0, -3.3)
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 1.7, 1.8)
	Kit.collider(self, shape, Vector3(0, 0.85, 0))
	_shape = get_child(-1)
