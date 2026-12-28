class_name CrewedGun
extends Armor
## Base dos canhões fixos operados por dois soldados; sem eles, param de mirar e de atirar.

## Ritmo da recarga conforme quantos estão no posto.
const RELOAD_PACE: Array[float] = [0.0, 0.6, 1.0]

## Lugar dos pés do artilheiro e do municiador: x e z em relação à torre, y a partir do chão.
var seats: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Rapidez com que a guarnição acompanha a torre ou troca de lugar.
var seat_speed := 2.2
## Verdadeiro quando a guarnição vai em cima da torre, com o artilheiro sentado.
var carries := false
## Guarnição viva. O primeiro é o artilheiro; se ele cai, o municiador assume.
var crew: Array[Enemy] = []

## Colisão do escudo e do canhão, que gira com a torre.
var _shield: CollisionShape3D
var _shield_rest: Transform3D


func _ready() -> void:
	super()
	_shield_rest = _shield.transform


## Põe o soldado na guarnição, já no posto. Chamar com o canhão em cena e antes de ele entrar nela.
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
	return _beside(seats[clampi(crew.find(e), 0, seats.size() - 1)])


## Onde cai o corpo de quem morre no posto: no chão, fora da plataforma.
func fall_spot(e: Enemy) -> Vector3:
	if not carries:
		return e.global_position
	var at := seats[clampi(crew.find(e), 0, seats.size() - 1)]
	return _beside(Vector3(at.x, 0, at.z).normalized() * 2.3)


func _beside(at: Vector3) -> Vector3:
	var p := turret.global_transform * Vector3(at.x, 0, at.z)
	p.y = global_position.y + at.y
	return p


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
	_shield.transform = Transform3D(turret.basis) * _shield_rest
