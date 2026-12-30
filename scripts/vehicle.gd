class_name Vehicle
extends Armor
## Base do que o jogador pode dirigir: entrada, metralhadora, reparo e ponto de vista.
## Quem dirige (jogador ou IA) só preenche os comandos; o movimento fica em cada veículo.

const REPAIR_DELAY := 6.0

var world: World
var driver: Player
## Ponto de entrada do jogador; acompanha o veículo.
var entry: Interactable
var entry_action := "entrar"
## Nome da vida no painel.
var hull_name := "BLINDAGEM"
var repair_rate := 35.0
## Lugares de saída, em relação ao veículo.
var exits: Array[Vector3] = [Vector3(-3.0, 0, 0), Vector3(3.0, 0, 0), Vector3(0, 0, 4.8), Vector3(0, 0, -4.8)]
## Botão direito aproxima a visão.
var has_sight := false
## Recuo da câmera externa.
var chase := 10.5
## Onde a arma está apontando de fato (para a mira na tela).
var gun_hit := Vector3.ZERO

var machine_gun := false
## Aquecimento da metralhadora, de 0 a 1; em 1 ela trava até esfriar.
var heat := 0.0
var overheated := false
var mg_interval := 0.09
var mg_damage := 24.0
## Dano por bala em equipamento sem blindagem.
var mg_armor_damage := 5.0
var mg_range := 220.0
var mg_spread := 0.006
var mg_heat := 0.055
## Velocidade e espessura do risco de cada bala, só visual.
var mg_tracer := Vector2(260.0, 0.018)
## Alcance do olhar e da mira.
var look_range := 400.0
## Aviso para quem dirige, como a tecla para decolar.
var notice := ""

var _coax := Marker3D.new()
var _mg_cd := 0.0
var _since_hit := 99.0
var _noise_cd := 0.0
var engine_damage := 0.0
var broken_track := 0.0
var engine_pos := Vector3(0, 1.5, 2.4)
var _damage_smoke: CPUParticles3D
var _damage_smoke_level := 0


func direct_hit(amount: float, from: Vector3, point: Vector3) -> void:
	if not alive:
		return
	if point.is_finite():
		var p := to_local(point)
		if self is Tank and absf(p.x) > 1.05 and p.y < 1.1:
			broken_track = 5.0
		elif p.z * signf(engine_pos.z) >= absf(engine_pos.z) * 0.55:
			engine_damage = minf(1.0, engine_damage + amount / (max_health * 0.18))
	super(amount, from, point)


func power_factor() -> float:
	return 1.0 - 0.65 * engine_damage


func _condition(delta: float) -> void:
	broken_track = maxf(0.0, broken_track - delta)
	if _since_hit > REPAIR_DELAY:
		engine_damage = move_toward(engine_damage, 0.0, delta * 0.25)
	var level := 0
	if health < max_health * 0.65 or engine_damage > 0.0:
		level = 2 if health < max_health * 0.3 or engine_damage > 0.7 else 1
	if level == _damage_smoke_level:
		return
	_damage_smoke_level = level
	if _damage_smoke:
		_damage_smoke.queue_free()
		_damage_smoke = null
	if level:
		var color := Color("272522") if level == 2 else Color("93918a")
		_damage_smoke = Fx.puffs(color, 9 * level, 1.7)
		_damage_smoke.gravity = Vector3(0.3, 1.6, 0)
		_damage_smoke.scale_amount_min = 0.12 * level
		_damage_smoke.scale_amount_max = 0.24 * level
		_damage_smoke.position = engine_pos
		add_child(_damage_smoke)
		_damage_smoke.emitting = true


func boarded(_player: Player) -> void:
	pass


func disembarked() -> void:
	pass


func _ready() -> void:
	super()
	damaged.connect(func(_from: Vector3) -> void: _since_hit = 0.0)


## Lê as teclas do jogador.
func control(_player: Player) -> void:
	pass


## Veículo aliado sem ninguém dentro.
func _idle() -> void:
	machine_gun = false


## De onde o jogador vê em primeira pessoa.
func eye() -> Vector3:
	return turret.get_global_transform_interpolated().origin


## Centro da câmera externa.
func pivot() -> Vector3:
	return eye()


func view_roll() -> float:
	return 0.0


## Quanto a visão se abre com a velocidade, em graus.
func view_fov() -> float:
	return 0.0


## Alterna entre o interior e o exterior do modelo.
func show_inside(_on: bool) -> void:
	pass


## Motivo para não poder sair agora, ou "" quando pode.
func leave_block() -> String:
	return ""


func _physics_process(delta: float) -> void:
	super(delta)
	_since_hit += delta
	_condition(delta)
	if team == Team.PLAYER:
		var crew := Progress.has_gear("oficina")
		if _since_hit > (REPAIR_DELAY * 0.67 if crew else REPAIR_DELAY):
			health = minf(health + repair_rate * (1.4 if crew else 1.0) * delta, max_health)
		if driver == null:
			_idle()
	_fire_machine_gun(delta)
	if entry:
		entry.pos = center()
	if driver:
		_update_gun_hit()


## Barulho que atrai a infantaria, uma vez por segundo.
func _make_noise(delta: float, radius: float) -> void:
	_noise_cd -= delta
	if _noise_cd <= 0.0:
		_noise_cd = 1.0
		get_tree().call_group("enemies", "hear", global_position, radius)


func _fire_machine_gun(delta: float) -> void:
	_mg_cd = maxf(_mg_cd - delta, 0.0)
	heat = maxf(heat - delta * 0.32, 0.0)
	if overheated and heat < 0.25:
		overheated = false
	if not machine_gun or overheated or _mg_cd > 0.0:
		return
	_mg_cd = mg_interval
	heat += mg_heat
	if heat >= 1.0:
		overheated = true
	# Pequeno desvio próprio, para não depender da torre alinhar por completo.
	var from := _coax.global_position
	var dir := barrel_dir()
	var wish := (aim_point - from).normalized()
	if dir.angle_to(wish) < 0.2:
		dir = wish
	dir = (dir + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * mg_spread).normalized()
	var to := from + dir * mg_range
	var mask := Game.LAYER_SIGHT | Game.LAYER_ENEMY | Game.LAYER_VEHICLE | Game.LAYER_PLAYER
	var hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()]))
	if hit:
		to = hit.position
		if hit.collider is CemeteryBell:
			hit.collider.strike()
			Fx.root.impact(to, hit.normal, CemeteryBell.RIM)
		elif hit.collider is Enemy:
			var damage := mg_damage
			if hit.collider is PatientZero:
				damage *= hit.collider.bullet_scale(to)
			var head: bool = hit.collider is Infected and hit.collider.is_head(to)
			hit.collider.take_damage(damage, global_position, head)
			Fx.root.impact(to, hit.normal, Color(0.5, 0.08, 0.06))
			var kills: Array[bool] = [not hit.collider.is_alive()]
			hit_result.emit(kills)
		elif hit.collider is Player:
			hit.collider.take_damage(7.0, global_position)
		elif hit.collider is Armor:
			Fx.root.impact(to, hit.normal, Color(1.0, 0.8, 0.4))
			Sfx.play_at("ping", to, -8.0)
			if hit.collider.team != team and hit.collider.take_bullet(mg_armor_damage, global_position, to):
				var kills: Array[bool] = [not hit.collider.alive]
				hit_result.emit(kills)
		else:
			Fx.root.impact(to, hit.normal, World.dirt, hit.collider)
	Fx.root.tracer(from, to, Color(1.0, 0.8, 0.45), mg_tracer.x, mg_tracer.y)
	Fx.root.flash(from)
	Sfx.play_at("machine_gun", from, 0.0)


func _update_gun_hit() -> void:
	var from := gun.global_position
	var to := from + barrel_dir() * look_range
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		from, to, Game.LAYER_SIGHT | Game.LAYER_VEHICLE | Game.LAYER_ENEMY, [get_rid()]))
	gun_hit = hit.position if hit else to


func _destroy() -> void:
	if _damage_smoke:
		_damage_smoke.queue_free()
	if entry:
		entry.enabled = false
	super()
	if driver:
		driver.take_damage(9999.0, global_position, true)


func exit_transform() -> Transform3D:
	return global_transform
