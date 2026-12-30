class_name Airframe
extends Node3D
## Modelo de helicóptero, usado pelo de resgate e pelos de combate.
## Quem usa chama spin() a cada passo para girar as pás.

## Lugares na beira das portas, dois de cada lado, com as pernas para fora.
const SEATS: Array[Vector3] = [Vector3(0.8, 0.875, -0.75), Vector3(-0.8, 0.875, -0.75),
	Vector3(0.8, 0.875, 1.15), Vector3(-0.8, 0.875, 1.15)]

var paint := Color(0.29, 0.34, 0.27)
## Asas curtas com lança-foguetes.
var armed := false
## Nariz e cabine do piloto: somem na visão em primeira pessoa.
var nose := Node3D.new()
var rotor_power := 0.0
var rotor := Node3D.new()
var tail := Node3D.new()
var stripe := Color(0.85, 0.83, 0.75)

## Soldados a bordo, pelo índice do lugar.
var passengers: Dictionary[int, SoldierBody] = {}

var _dust: CPUParticles3D


func _init(color := Color(0.29, 0.34, 0.27), with_weapons := false) -> void:
	paint = color
	armed = with_weapons


func _ready() -> void:
	add_to_group("airframes")
	var dark := Color(0.14, 0.15, 0.15)
	var glass := Color(0.12, 0.17, 0.21)
	# Cabine aberta dos lados, para se ver a paisagem de dentro.
	Kit.box(self, Vector3(2.1, 0.25, 3.4), Vector3(0, 0.75, 0.1), paint)
	Kit.box(self, Vector3(2.1, 0.16, 3.5), Vector3(0, 2.5, 0.1), paint)
	Kit.box(self, Vector3(2.1, 1.6, 0.15), Vector3(0, 1.65, 1.75), paint)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.45, 1.7]:
			Kit.box(self, Vector3(0.12, 1.7, 0.16), Vector3(x, 1.65, z), paint)
		# Esqui de pouso
		Kit.box(self, Vector3(0.11, 0.1, 4.2), Vector3(x * 1.15, 0.05, -0.2), dark)
		for z: float in [-1.3, 1.0]:
			Kit.box(self, Vector3(0.08, 0.7, 0.08), Vector3(x * 1.05, 0.38, z), dark, Vector3(0, 0, x * 0.25))
	# Cabine do piloto e nariz
	add_child(nose)
	Kit.box(nose, Vector3(2.1, 0.95, 1.5), Vector3(0, 1.1, -2.2), paint)
	Kit.box(nose, Vector3(1.95, 0.85, 1.35), Vector3(0, 1.98, -2.1), glass)
	Kit.box(nose, Vector3(2.1, 0.12, 1.5), Vector3(0, 2.46, -2.1), paint)
	Kit.box(nose, Vector3(1.6, 0.6, 0.9), Vector3(0, 0.98, -3.25), paint)
	Kit.box(nose, Vector3(1.5, 0.12, 0.5), Vector3(0, 1.36, -3.1), glass, Vector3(-0.45, 0, 0))
	# Motor, cauda e estabilizadores
	Kit.box(self, Vector3(1.4, 0.5, 2.6), Vector3(0, 2.82, 0.4), paint.darkened(0.12))
	Kit.box(self, Vector3(0.8, 0.9, 1.0), Vector3(0, 2.1, 2.2), paint)
	Kit.box(self, Vector3(0.42, 0.45, 4.4), Vector3(0, 2.25, 4.6), paint)
	Kit.box(self, Vector3(0.12, 1.5, 0.8), Vector3(0, 2.9, 6.7), paint.darkened(0.12), Vector3(0.3, 0, 0))
	Kit.box(self, Vector3(2.0, 0.08, 0.55), Vector3(0, 2.3, 5.9), paint.darkened(0.12))
	Kit.box(self, Vector3(0.45, 0.4, 0.4), Vector3(0, 2.3, 3.6), stripe)
	if armed:
		Kit.box(self, Vector3(4.4, 0.1, 0.7), Vector3(0, 1.0, 0.3), paint.darkened(0.12))
		for x: float in [-1.9, 1.9]:
			Kit.cylinder(self, 0.27, 0.27, 1.5, Vector3(x, 0.78, 0.15), dark, Vector3(PI / 2.0, 0, 0), 9)
			for i in 6:
				var a := TAU * i / 6.0
				Kit.box(self, Vector3(0.09, 0.09, 0.03), Vector3(x + cos(a) * 0.16, 0.78 + sin(a) * 0.16, -0.61), Color(0.4, 0.38, 0.34))

	rotor.position = Vector3(0, 3.35, 0.1)
	add_child(rotor)
	Kit.cylinder(rotor, 0.12, 0.16, 0.5, Vector3(0, -0.15, 0), dark)
	Kit.box(rotor, Vector3(0.32, 0.04, 9.6), Vector3.ZERO, dark)
	Kit.box(rotor, Vector3(9.6, 0.04, 0.32), Vector3.ZERO, dark)
	tail.position = Vector3(0.2, 3.2, 6.9)
	add_child(tail)
	Kit.box(tail, Vector3(0.04, 1.7, 0.14), Vector3.ZERO, dark)
	Kit.box(tail, Vector3(0.04, 0.14, 1.7), Vector3.ZERO, dark)

	_dust = Fx.puffs(World.dirt.lightened(0.18), 46, 1.2)
	_dust.top_level = true
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_dust.emission_ring_axis = Vector3.UP
	_dust.emission_ring_radius = 5.0
	_dust.emission_ring_inner_radius = 2.0
	_dust.emission_ring_height = 0.2
	_dust.radial_accel_min = 8.0
	_dust.radial_accel_max = 14.0
	_dust.scale_amount_min = 0.2
	_dust.scale_amount_max = 0.7
	add_child(_dust)


## Olhos do jogador voltados para fora, junto à abertura da porta.
func door(side: float, rear := false) -> Marker3D:
	var seat := Marker3D.new()
	seat.position = Vector3(side * 0.18, 1.76, 0.87 if rear else -0.62)
	seat.rotation.y = -side * PI / 2.0
	add_child(seat)
	return seat


## Senta um soldado, de preferência na porta do lado pedido (-1 ou 1).
func take_aboard(body: SoldierBody, side: float, reserved := -1) -> void:
	var free := range(SEATS.size()).filter(func(i: int) -> bool: return i != reserved and not passengers.has(i))
	if free.is_empty():
		body.queue_free()
		return
	var near := free.filter(func(i: int) -> bool: return SEATS[i].x * side > 0.0)
	var pick: int = free[0] if near.is_empty() else near[0]
	passengers[pick] = body
	add_child(body)
	body.position = SEATS[pick]
	body.rotation = Vector3(0, -signf(SEATS[pick].x) * PI / 2.0, 0)
	body.sit()
	body.reset_physics_interpolation()


## Esvazia o primeiro lugar ocupado e devolve onde ele fica.
func let_off() -> Vector3:
	var i: int = passengers.keys().min()
	passengers[i].queue_free()
	passengers.erase(i)
	return SEATS[i]


func spin(delta: float, power := 1.0) -> void:
	rotor_power = power
	rotor.rotation.y = fposmod(rotor.rotation.y + delta * 24.0 * power, TAU)
	tail.rotation.x = fposmod(tail.rotation.x + delta * 34.0 * power, TAU)


## Poeira que o vento das pás levanta perto do chão.
func wash(ground_y: float, reach := 14.0) -> void:
	_dust.global_position = Vector3(global_position.x, ground_y + 0.3, global_position.z)
	_dust.emitting = global_position.y - ground_y < reach


func still() -> void:
	rotor_power = 0.0
	_dust.emitting = false
