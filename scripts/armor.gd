class_name Armor
extends CharacterBody3D
## Base dos blindados, canhões e construções com vida: torre, tiro, dano e destruição.

signal destroyed(armor: Armor)
signal damaged(from: Vector3)
## Resultado dos próprios tiros: um item por alvo atingido, verdadeiro se destruído.
signal hit_result(kills: Array[bool])

enum Team { PLAYER, ENEMY }
## Lado da blindagem atingido.
enum Side { FRONT, FLANK, REAR }

const SHELL_SPEED := 120.0
const BURNT := Color(0.12, 0.11, 0.1)

var team := Team.ENEMY
var max_health := 500.0
var health := 500.0
var alive := true
## Blindagem forte na frente e fraca atrás.
var directional := true
## Sem blindagem: sofre em cheio também com explosões próximas.
var soft := false
## Balas não furam; falso para radares, antiaéreos e helicópteros.
var bulletproof := true
var reload_time := 3.0
var reload_left := 0.0
var shell_damage := 130.0
var shell_speed := SHELL_SPEED
## Velocidade da torre, em radianos por segundo.
var turn_rate := 0.9
var pitch_rate := 0.6
var yaw_limit := PI
## Limites do cano em relação ao casco; folga para mirar também em ladeiras.
var pitch_min := -0.36
var pitch_max := 0.5
var aim_point := Vector3.ZERO
var last_damage := 0.0
var last_side := Side.FRONT

## Não leva dano, como no fim da missão.
var safe := false
var model := Node3D.new()
var turret := Node3D.new()
var gun := Node3D.new()
var muzzle := Marker3D.new()

var _recoil := 0.0
var _gun_rest := Vector3.ZERO


func _ready() -> void:
	add_to_group("armor")
	collision_layer = Game.LAYER_VEHICLE
	collision_mask = Game.LAYER_SOLID | Game.LAYER_VEHICLE | Game.LAYER_LIMIT
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	# Escorrega ao raspar em obstáculos, em vez de parar.
	wall_min_slide_angle = 0.0
	add_child(model)
	model.add_child(turret)
	turret.add_child(gun)
	gun.add_child(muzzle)
	_build()
	_gun_rest = gun.position
	health = max_health
	aim_point = to_global(Vector3(0, 1.8, -100))


## Monta o modelo e a colisão.
func _build() -> void:
	pass


func center() -> Vector3:
	return global_position + Vector3(0, 1.4, 0)


func barrel_dir() -> Vector3:
	return -gun.global_basis.z.normalized()


## Se há quem opere a arma; falso cala um canhão que perdeu a guarnição.
func manned() -> bool:
	return true


## Se quem opera a arma percebeu o jogador a pé, já dentro do alcance.
func spots_infantry() -> bool:
	return true


## Verdadeiro quando o cano já aponta para o alvo.
func on_target(tolerance := 0.025) -> bool:
	return barrel_dir().angle_to(aim_point - gun.global_position) < tolerance


func _physics_process(delta: float) -> void:
	reload_left = maxf(reload_left - delta, 0.0)
	var to := model.global_basis.inverse() * (aim_point - gun.global_position)
	var flat := Vector2(to.x, to.z).length()
	if flat > 0.5:
		turret.rotation.y = rotate_toward(turret.rotation.y,
			clampf(atan2(-to.x, -to.z), -yaw_limit, yaw_limit), turn_rate * delta)
		gun.rotation.x = rotate_toward(gun.rotation.x,
			clampf(atan2(to.y, flat), pitch_min, pitch_max), pitch_rate * delta)
	_recoil = move_toward(_recoil, 0.0, delta * 2.2)
	gun.position = _gun_rest + Vector3(0, 0, 0.55 * _recoil * _recoil)


func fire() -> bool:
	if not alive or reload_left > 0.0:
		return false
	reload_left = reload_time
	_recoil = 1.0
	var dir := barrel_dir()
	# Sai do começo do cano: encostado num muro, o tiro não atravessa.
	var shell := Shell.launch(gun.global_position, dir * shell_speed, shell_damage, self)
	shell.landed.connect(func(kills: Array[bool]) -> void: hit_result.emit(kills))
	_load_shell(shell)
	Fx.root.muzzle_blast(muzzle.global_position, dir)
	Sfx.play_at("cannon", muzzle.global_position, 6.0, 500.0)
	if team == Team.PLAYER:
		get_tree().call_group("enemies", "hear", global_position, 90.0)
	return true


## Ajusta o projétil recém-disparado, conforme a munição.
func _load_shell(_shell: Shell) -> void:
	pass


func take_damage(amount: float, from: Vector3) -> void:
	if not alive or safe:
		return
	if directional:
		var to := global_basis.inverse() * (from - global_position)
		var angle := absf(atan2(to.x, -to.z))
		last_side = Side.REAR if angle > 2.2 else (Side.FLANK if angle > 0.9 else Side.FRONT)
		amount *= [1.0, 1.25, 1.6][last_side]
	if team == Team.PLAYER:
		amount *= Game.level().hurt
	last_damage = amount
	health = maxf(health - amount, 0.0)
	damaged.emit(from)
	if health <= 0.0:
		_destroy()


func direct_hit(amount: float, from: Vector3, _point: Vector3) -> void:
	take_damage(amount, from)


## Tiro de arma leve. Devolve se furou.
func take_bullet(amount: float, from: Vector3, point := Vector3.INF) -> bool:
	if bulletproof or not alive:
		return false
	direct_hit(amount, from, point)
	return true


func _destroy() -> void:
	alive = false
	remove_from_group("armor")
	_burn()
	destroyed.emit(self)


## Explode e vira destroço.
func _burn() -> void:
	set_physics_process(false)
	# O destroço vira cobertura: para balas, tanques e a visão dos inimigos.
	collision_layer = Game.LAYER_WORLD | Game.LAYER_SOLID
	Blast.at(center(), 6.0, 90.0, self, 0.2)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = Kit.new_material(BURNT.lightened(randf() * 0.08))
	_wreck()
	Fx.root.smoke_column(global_position + Vector3(0, 1.8, 0.4), Color(0.17, 0.15, 0.14), 0.7, 45)


## Deformação do modelo ao ser destruído.
func _wreck() -> void:
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
	tw.tween_property(turret, "rotation:z", randf_range(-0.22, 0.22), 0.35)
	tw.tween_property(turret, "position", turret.position + Vector3(randf_range(-0.3, 0.3), 0.12, 0.3), 0.35)
	tw.tween_property(gun, "rotation:x", -0.17, 0.5)
