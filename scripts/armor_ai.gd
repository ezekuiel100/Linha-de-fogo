class_name ArmorAI
extends Node
## Tripulação inimiga de um blindado ou canhão: procura, mira, atira e se reposiciona.

## Intervalo mínimo entre tiros de dois canhões diferentes, para sempre haver tempo de reagir.
const VOLLEY_GAP := 1.5

static var _next_shot := 0

var armor: Armor
var player: Player
var world: World
## Verdadeiro para quem já chega sabendo onde o jogador está.
var alert := false
var sight := 130.0
## Erro da pontaria: metros de desvio para cada metro de distância.
var error_rate := 0.02
## Tempo com o cano já alinhado antes de atirar.
var settle := 0.7
## Quanto antecipa o movimento do alvo; abaixo de 1, andar de lado continua sendo uma defesa.
var lead := 0.55
var tolerance := 0.03
## Quanto do míssil já está travado no jogador; em 1, dispara.
var lock := 0.0

var _think := 0.0
var _sees := false
var _last_seen := Vector3.ZERO
var _error := Vector3.ZERO
var _aligned := 0.0
var _path := PackedVector3Array()
var _path_i := 0
var _move_cd := 0.0
var _stuck := 0.0
var _back_off := 0.0
## Recuo de frente para o jogador, para recarregar com pouca vida.
var _withdraw := 0.0


func _ready() -> void:
	_think = randf() * 0.2
	_move_cd = randf_range(1.0, 4.0)
	_reroll()
	if armor is Tank and not alert:
		sight = 95.0 # a guarda espera o jogador se aproximar
	armor.damaged.connect(func(_from: Vector3) -> void:
		alert = true
		_last_seen = player.global_position)


func _physics_process(delta: float) -> void:
	if not armor.alive:
		queue_free()
		return
	if not armor.manned():
		_sees = false
		_aligned = 0.0
		return
	_think -= delta
	if _think <= 0.0:
		_think = 0.2
		_look()
	if alert:
		_aim_and_fire(delta)
	if armor is Tank:
		_drive(armor as Tank, delta)


func _look() -> void:
	_sees = false
	if not player.alive or player.seat:
		return
	var eye := armor.turret.global_position + Vector3(0, 0.9, 0)
	# A pé, o jogador só é notado bem mais perto.
	if eye.distance_to(player.chest()) > (sight if player.vehicle else 55.0):
		return
	if not player.vehicle and not armor.spots_infantry():
		return
	if Fx.root.smoke_blocks(eye, player.chest()):
		return
	for target: Vector3 in [player.chest(), player.eyes()]:
		var q := PhysicsRayQueryParameters3D.create(eye, target, Game.LAYER_SIGHT)
		if armor.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			_sees = true
			alert = true
			_last_seen = player.global_position
			return


func _aim_and_fire(delta: float) -> void:
	var target := player.chest() if _sees else _last_seen + Vector3(0, 1.4, 0)
	var dist := target.distance_to(armor.gun.global_position)
	if _sees and player.vehicle:
		target += player.vehicle.velocity * (dist / armor.shell_speed) * lead
	armor.aim_point = target + _error * dist * error_rate * Game.level().aim
	_aligned = _aligned + delta if _sees and armor.on_target(tolerance) else 0.0
	if armor is Tank:
		armor.machine_gun = _sees and player.vehicle == null and dist < 50.0 and fmod(Time.get_ticks_msec() / 1000.0, 2.5) < 0.8
	if _aligned > settle and armor.reload_left <= 0.0 and Engine.get_physics_frames() >= _next_shot:
		if armor.fire():
			_next_shot = Engine.get_physics_frames() + int(VOLLEY_GAP * Engine.physics_ticks_per_second)
			_aligned = 0.0
			_reroll()


func _reroll() -> void:
	_error = Vector3(randfn(0, 1), randfn(0, 0.5), randfn(0, 1))


func _drive(tank: Tank, delta: float) -> void:
	tank.throttle = 0.0
	tank.steer = 0.0
	if not alert or not player.alive:
		return
	if _back_off > 0.0:
		_back_off -= delta
		tank.throttle = -0.8
		tank.steer = 0.5
		return
	var foe := _flat(_last_seen - tank.global_position)
	var off := _flat(-tank.global_basis.z).angle_to(foe)
	# Com pouca vida, recua devagar enquanto recarrega, sempre mostrando a frente.
	if tank.health < tank.max_health * 0.45 and _sees and tank.reload_left > 1.0 and foe.length() < 90.0 and _withdraw < 6.0:
		_withdraw += delta
		tank.steer = clampf(-off * 2.5, -1.0, 1.0)
		tank.throttle = -0.7 if absf(off) < 0.6 else 0.0
		return
	_move_cd -= delta
	if _move_cd <= 0.0:
		_withdraw = 0.0
		_move_cd = randf_range(6.0, 11.0)
		_path = world.tank_path(tank.global_position, _pick_position(tank))
		_path_i = 0
	while _path_i < _path.size() and _flat(_path[_path_i] - tank.global_position).length() < 3.0:
		_path_i += 1
	if _path_i >= _path.size():
		# Parado, a blindagem forte fica virada para o jogador.
		if absf(off) > 0.08:
			tank.steer = clampf(-off * 2.5, -1.0, 1.0)
		return
	var to := _flat(_path[_path_i] - tank.global_position)
	var ahead := _flat(-tank.global_basis.z)
	var turn := ahead.angle_to(to)
	tank.steer = clampf(-turn * 2.5, -1.0, 1.0)
	tank.throttle = 0.75 if absf(turn) < 0.6 else 0.0
	# Preso em outro tanque ou destroço: dá ré e tenta outro caminho.
	_stuck = _stuck + delta if tank.throttle > 0.0 and absf(tank.speed) < 0.6 else 0.0
	if _stuck > 1.6:
		_stuck = 0.0
		_back_off = 1.6
		_move_cd = 0.0


## Procura um lugar com linha de tiro, a uma distância confortável do jogador.
func _pick_position(tank: Tank) -> Vector3:
	var best := tank.global_position
	var best_score := -INF
	for i in 10:
		var a := randf() * TAU
		var guess := tank.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(15.0, 45.0)
		guess = guess.clampf(-world.limit + 8.0, world.limit - 8.0)
		var p := world.ground(guess.x, guess.z, 2.4)
		var dist := p.distance_to(_last_seen)
		var score := -absf(dist - 65.0) * 0.5 + randf() * 10.0
		var q := PhysicsRayQueryParameters3D.create(p, _last_seen + Vector3(0, 1.6, 0), Game.LAYER_WORLD)
		if armor.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			score += 12.0
		# Prefere os lados do tanque do jogador, onde a blindagem é mais fraca.
		if player.vehicle is Tank:
			var bearing := _flat(-player.vehicle.global_basis.z).angle_to(_flat(p - _last_seen))
			score += 7.0 * minf(absf(bearing) / 1.2, 1.0)
		if score > best_score:
			best_score = score
			best = p
	return best


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
