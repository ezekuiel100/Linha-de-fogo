class_name ChopperAI
extends ArmorAI
## Piloto inimigo: circula o jogador a meia distância, com rajadas e foguetes espaçados.

const DISTANCE := 62.0
## Folga sobre o terreno, para passar por cima das árvores.
const CLEARANCE := 21.0

var _orbit := 1.0
var _orbit_cd := 0.0
var _burst_t := 0.0
var _rocket_cd := 5.0
var _height := 0.0


func _ready() -> void:
	super()
	alert = true
	sight = 170.0
	error_rate = 0.03
	_last_seen = player.global_position


func _physics_process(delta: float) -> void:
	if not armor.alive:
		queue_free()
		return
	_think -= delta
	if _think <= 0.0:
		_think = 0.2
		_look()
		# De longe ele sabe só a direção geral.
		if not _sees and player.alive:
			_last_seen = player.global_position
	_steer(armor as Chopper, delta)


func _steer(c: Chopper, delta: float) -> void:
	_orbit_cd -= delta
	if _orbit_cd <= 0.0:
		_orbit_cd = randf_range(3.5, 7.0)
		_orbit = -_orbit if randf() < 0.6 else _orbit
		_height = randf_range(-4.0, 9.0)
		_reroll()
	var to := _last_seen - c.global_position
	to.y = 0.0
	var dist := to.length()
	var ahead := to / maxf(dist, 0.1)
	var wish := ahead * clampf((dist - DISTANCE) / 25.0, -1.0, 1.0) + ahead.cross(Vector3.UP) * _orbit * 0.7
	var local := c.global_basis.inverse() * wish.limit_length(0.8)
	var floor_y := world.height(c.global_position.x, c.global_position.z) + CLEARANCE
	c.move = Vector3(local.x, clampf((maxf(_last_seen.y + _height, floor_y) - c.global_position.y) / 6.0, -1.0, 1.0), -local.z)
	c.heading = atan2(-to.x, -to.z)

	var target := player.chest()
	var speed := player.vehicle.velocity if player.vehicle else player.velocity
	c.aim_point = target + speed * 0.12 + _error * dist * error_rate * Game.level().aim
	_burst_t = fmod(_burst_t + delta, 3.4)
	c.machine_gun = _sees and _burst_t < 1.0 and dist < 150.0
	_rocket_cd -= delta
	c.fire_rockets = _sees and _rocket_cd < 0.25 and dist < 130.0
	if _rocket_cd <= 0.0:
		_rocket_cd = randf_range(5.5, 8.0)
	if c.threat == Aircraft.Threat.MISSILE:
		c.drop_flares()
