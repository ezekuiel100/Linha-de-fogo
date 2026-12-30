class_name Weapon
extends Node3D
## Mãos do jogador: tiro, recarga, mira, troca de arma e granadas.

signal hit_enemy(killed: bool, headshot: bool)
signal fired

const Motion := preload("res://scripts/gun_motion.gd")
const THROW_ORIGIN := Vector3(-0.2, -0.05, -0.55)
const RANGE := 300.0
const SWAP_TIME := 0.4
const THROW_TIME := 0.55
## Momento do arremesso em que a granada sai da mão.
const THROW_RELEASE := 0.2
const THROW_SPEED := 15.0
## Sem o cinto de granadas.
const MAX_GRENADES := 3
const BELT_GRENADES := 5
const ROCKET_SPEED := 60.0
const ROCKET_RADIUS := 6.0
const ROCKET_SPLASH := 165.0

var player: Player
var guns: Array[Gun] = []
var gun: Gun
var max_grenades := BELT_GRENADES if Progress.has_gear("cinto") else MAX_GRENADES
var grenades := max_grenades
var aim_amount := 0.0
var spread := 0.01
var reloading := false
## Guardada: as mãos somem e nada responde.
var holstered := false:
	set(on):
		if on == holstered:
			return
		holstered = on
		if on:
			stow()
		else:
			draw()
## Balas disparadas e balas que acertaram alguém, para as estatísticas.
var shots := 0
var hits := 0
var ammo: int:
	get: return gun.ammo
var reserve: int:
	get: return gun.reserve

var _cooldown := 0.0
var _reload_t := 0.0
var _lower_from := -1.0
var _swap_t := 0.0
var _next: Gun
var _throw_t := 0.0
var _thrown := true
var _motion := Motion.new()
var _reload_audio: AudioStreamPlayer
var _kick := 0.0
var _kick_side := 0.0
var _breath := 0.0
var _bob_t := 0.0
var _dry := false
## Falta puxar a telha ou o ferrolho depois do tiro.
var _cycling := false
var _pending_reload := false
var _latched := false
var _sway := Vector2.ZERO
var _last_look := Vector2.ZERO
var _sprint_amount := 0.0


func _ready() -> void:
	guns = [Gun.primary(Game.primary), Gun.pistol()]
	if Game.operation and Game.operation.kit == Game.Plan.KitChoice.GRENADES:
		max_grenades += 2
		grenades = max_grenades
	_apply_cargo()
	for g in guns:
		g.visible = false
		add_child(g)
	gun = guns[0]
	draw()


## Troca a arma principal, antes de a missão começar.
func equip(index: int) -> void:
	stow()
	guns[0].hide()
	guns[0].queue_free()
	guns[0] = Gun.primary(index)
	_apply_cargo()
	add_child(guns[0])
	guns[1].visible = false
	gun = guns[0]
	draw()


func _apply_cargo() -> void:
	if Game.operation and Game.operation.kit == Game.Plan.KitChoice.AMMO:
		var primary := guns[0]
		primary.max_reserve += primary.mag_size
		primary.reserve += primary.mag_size


func _cancel_reload() -> void:
	# A arma baixa na pose em que estava, mesmo com o carregador fora.
	_lower_from = reload_progress() if reloading and not gun.shell_by_shell else -1.0
	_pending_reload = false
	reloading = false
	if is_instance_valid(_reload_audio):
		_reload_audio.stop()
		_reload_audio.queue_free()
	_reload_audio = null


## Entrar em um veículo nunca deixa um arremesso ou uma troca para a saída.
func stow() -> void:
	hide()
	_cancel_reload()
	_lower_from = -1.0
	if not _thrown:
		grenades = mini(max_grenades, grenades + 1)
	_thrown = true
	_throw_t = 0.0
	_swap_t = 0.0
	_next = null
	_cooldown = 0.0
	_cycling = false
	_latched = false
	_dry = false
	aim_amount = 0.0
	_kick = 0.0
	_sway = Vector2.ZERO
	_sprint_amount = 0.0


func draw() -> void:
	_motion = Motion.new()
	_last_look = Vector2(player.yaw, player.pitch)
	_animate(0.0, 0.0)
	visible = not holstered


## Olhando pela luneta: a arma some e a interface desenha a mira.
func scoped() -> bool:
	return gun.scoped and aim_amount > 0.8


func reload_progress() -> float:
	return clampf(_reload_t / gun.reload_time, 0.0, 1.0) if reloading else 0.0


func busy_aiming() -> bool:
	return Input.is_action_pressed("aim") or Input.is_action_pressed("fire")


## A nova direção da câmera no chão não deve receber a rajada da porta.
func wait_for_release() -> void:
	_latched = Input.is_action_pressed("fire")


func hands_free() -> bool:
	return _swap_t <= 0.0 and _throw_t <= 0.0


func is_full() -> bool:
	return grenades == max_grenades and guns.all(func(g: Gun) -> bool: return g.is_full())


func refill() -> void:
	for g in guns:
		g.reserve = g.max_reserve
		if not (g == gun and reloading):
			g.ammo = g.mag_size
	grenades = max_grenades
	Sfx.play("reload", -4.0)


func select(index: int) -> void:
	if not hands_free() or guns[index] == gun:
		return
	_cancel_reload()
	_next = guns[index]
	_swap_t = SWAP_TIME
	Sfx.play("swap", -6.0)


func _process(delta: float) -> void:
	if not player.alive or player.vehicle or holstered:
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_kick *= exp(-lerpf(21.0, 12.0, clampf(gun.kick / 3.2, 0, 1)) * delta)
	_update_hands(delta)

	var aiming := Input.is_action_pressed("aim") and hands_free() and not reloading and not player.sprinting
	aim_amount = move_toward(aim_amount, 1.0 if aiming else 0.0, delta * gun.aim_rate)

	if reloading:
		_reload_t += delta
		if _reload_t >= gun.reload_time:
			var take := mini(1 if gun.shell_by_shell else gun.mag_size - gun.ammo, gun.reserve)
			gun.ammo += take
			gun.reserve -= take
			reloading = false
			if gun.shell_by_shell:
				_start_reload()
		if gun.shell_by_shell and gun.ammo > 0 and Input.is_action_just_pressed("fire"):
			_cancel_reload()
	elif hands_free() and (Input.is_action_just_pressed("reload") or _pending_reload):
		# Guarda o toque em R enquanto a mesma mão termina de operar a arma.
		_pending_reload = gun.slide_travel > 0 and _cooldown > gun.interval * (0.22 if gun.shell_by_shell else 0.05)
		if not _pending_reload:
			_start_reload()
	elif hands_free() and gun.rocket and gun.ammo == 0 and _cooldown <= 0.0:
		_start_reload()
	if _cycling and _cooldown < gun.interval * 0.65:
		_cycling = false
		Sfx.play("pump" if gun.shell_by_shell else "bolt", -4.0)
		_eject()

	if not Input.is_action_pressed("fire"):
		_dry = false
		_latched = false
	elif hands_free() and not reloading and not player.sprinting and _cooldown <= 0.0:
		if gun.ammo > 0:
			if not _latched:
				_latched = not gun.automatic
				_fire()
		elif not _dry:
			_dry = true
			Sfx.play("click")
			_start_reload()

	var moving := Vector2(player.velocity.x, player.velocity.z).length()
	var goal := lerpf(gun.hip_spread, gun.aim_spread, aim_amount) + moving * lerpf(0.0035, 0.001, aim_amount)
	if player.crouching:
		goal *= 0.65
	if not player.seat and not player.is_on_floor():
		goal += 0.04
	spread = lerpf(spread, goal, 1.0 - exp(-8.0 * delta))
	_animate(delta, moving)


## Troca de arma e arremesso de granada: enquanto duram, as mãos ficam ocupadas.
func _update_hands(delta: float) -> void:
	if Input.is_action_just_pressed("weapon_1"):
		select(0)
	elif Input.is_action_just_pressed("weapon_2"):
		select(1)
	elif Input.is_action_just_pressed("weapon_swap"):
		select((guns.find(gun) + 1) % guns.size())
	elif not player.seat and Input.is_action_just_pressed("grenade") and hands_free() and grenades > 0:
		_cancel_reload()
		grenades -= 1
		_throw_t = THROW_TIME
		_thrown = false
		Sfx.play("throw", -4.0)

	if _swap_t > 0.0:
		_swap_t -= delta
		if _next and _swap_t <= SWAP_TIME / 2.0:
			gun.visible = false
			gun = _next
			_lower_from = -1.0
			_kick = 0.0
			aim_amount = 0.0
			_motion = Motion.new()
			gun.visible = true
			_cooldown = 0.0
			_cycling = false
			_next = null
	if _throw_t > 0.0:
		_throw_t -= delta
		if not _thrown and _throw_t <= THROW_TIME - THROW_RELEASE:
			_thrown = true
			_lower_from = -1.0
			_throw_grenade()


func _throw_grenade() -> void:
	var cam := player.camera
	var from := cam.global_position + cam.global_basis * THROW_ORIGIN
	# Encostado numa parede, a granada sairia do outro lado dela.
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, from, Game.LAYER_WORLD)
	if cam.get_world_3d().direct_space_state.intersect_ray(q):
		from = cam.global_position
	var g := Grenade.new()
	g.position = from
	g.linear_velocity = -cam.global_basis.z * THROW_SPEED + Vector3.UP * 2.6 + player.velocity * 0.4
	g.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	g.exploded.connect(_report_all)
	Fx.root.add_child(g)


func _start_reload() -> void:
	if reloading or gun.ammo == gun.mag_size or gun.reserve <= 0:
		return
	reloading = true
	_reload_t = 0.0
	# O som se ajusta à duração da recarga de cada arma.
	_reload_audio = Sfx.play(gun.reload_sound, 0.0, 0.0, Sfx.stream(gun.reload_sound).get_length() / gun.reload_time)
	_reload_audio.process_mode = Node.PROCESS_MODE_PAUSABLE


func _fire() -> void:
	fired.emit()
	_cooldown = gun.interval
	_cycling = gun.slide_travel > 0.0
	gun.ammo -= 1
	if gun.rocket:
		_launch_rocket()
	else:
		_fire_bullets()
		if not _cycling:
			_eject()
	if gun.flash:
		Fx.root.flash(gun.muzzle.global_position)
	Sfx.play(gun.sound, -5.0)
	get_tree().call_group("enemies", "hear", player.global_position, gun.noise)

	spread += lerpf(gun.bloom.x, gun.bloom.y, aim_amount)
	var strength := gun.kick * lerpf(1.0, 0.65, aim_amount) * (0.75 if player.crouching else 1.0)
	_kick_side = randf_range(-1.0, 1.0)
	_kick = minf(1.6, _kick * 0.65 + sqrt(strength))
	player.recoil += Vector2(_kick_side * 0.006, 0.013) * strength
	player.pitch = clampf(player.pitch + 0.0035 * strength, -1.5, 1.5)


## Nas armas manuais a cápsula só sai quando a ação abre.
func _eject() -> void:
	if not hands_free():
		return
	var port := Vector3(0.034, 0.021, 0.012)
	if gun.kind == Gun.Kind.PISTOL:
		port = Vector3(0.018, 0.01, -0.012)
	var velocity := player.velocity + gun.global_basis * Vector3(1.65, 1.45, -0.35)
	Fx.root.casing(gun.to_global(port), velocity, gun.shell_by_shell)


## Direção de um tiro, sorteada dentro da abertura da mira.
func _shot_dir() -> Vector3:
	var angle := randf() * TAU
	var r := sqrt(randf()) * spread
	return (player.camera.global_basis * Vector3(cos(angle) * r, sin(angle) * r, -1.0)).normalized()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, Game.LAYER_SIGHT | Game.LAYER_ENEMY | Game.LAYER_VEHICLE | Game.LAYER_CIVILIAN)
	return player.camera.get_world_3d().direct_space_state.intersect_ray(q)


## Junta o dano de todos os projéteis antes de aplicar: um tiro conta uma vez por alvo.
func _fire_bullets() -> void:
	var from := player.camera.global_position
	var hurt := {}
	var head_hurt := {}
	var impacts := {}
	var heard := {}
	for i in gun.pellets:
		var to := from + _shot_dir() * RANGE
		var hit := _ray(from, to)
		if hit:
			to = hit.position
			var target: Object = hit.collider
			var amount := gun.damage * gun.damage_share(from.distance_to(to))
			var sound := "impact"
			if target is CemeteryBell:
				target.strike()
				Fx.root.impact(to, hit.normal, CemeteryBell.RIM)
				sound = "ping"
			elif target is Hostage:
				# Não soma acerto, baixa nem experiência por fogo amigo.
				target.take_damage(amount)
				sound = "body"
			elif target is PracticeTarget:
				var head: bool = target.is_head(to)
				if head:
					amount *= gun.head_mult
					head_hurt[target] = head_hurt.get(target, 0.0) + amount
				hurt[target] = hurt.get(target, 0.0) + amount
				Fx.root.impact(to, hit.normal, Color(0.85, 0.8, 0.7))
			elif target is Enemy:
				var head: bool = target.is_head(to)
				var plated: bool = target.is_plated(from, head)
				if target is PatientZero:
					amount *= target.bullet_scale(to)
				if head:
					amount *= gun.head_mult
					head_hurt[target] = head_hurt.get(target, 0.0) + amount
				# A escopeta provoca uma reação no centro dos impactos, ponderada pelo dano.
				impacts[target] = impacts.get(target, Vector3.ZERO) + to * amount
				hurt[target] = hurt.get(target, 0.0) + amount
				Fx.root.impact(to, hit.normal, Color(1.0, 0.8, 0.4) if plated else Color(0.5, 0.08, 0.06))
				sound = "ping" if plated else "body"
			elif target is Armor:
				# Blindagem só solta faísca; equipamento comum estraga aos poucos.
				impacts[target] = to
				hurt[target] = hurt.get(target, 0.0) + amount * 0.2
				Fx.root.impact(to, hit.normal, Color(1.0, 0.8, 0.4))
				sound = "ping"
			else:
				Fx.root.impact(to, hit.normal, World.dirt, hit.collider)
			if not heard.has(sound):
				heard[sound] = true
				Sfx.play_at(sound, to, {"impact": -4.0, "ping": -6.0}.get(sound, 0.0))
				if sound == "impact":
					# A bala batendo também faz barulho: serve para distrair com a pistola.
					get_tree().call_group("enemies", "hear", to, 7.0)
		if gun.flash:
			Fx.root.tracer(gun.muzzle.global_position, to, Color(1.0, 0.85, 0.5))

	shots += 1
	if not hurt.is_empty():
		hits += 1
	for target: Object in hurt:
		var amount: float = hurt[target]
		if target is PracticeTarget:
			var head: bool = head_hurt.get(target, 0.0) >= amount * 0.5
			_report(target.take_hit(amount, head), head)
		elif target is Enemy:
			var head: bool = head_hurt.get(target, 0.0) >= amount * 0.5
			target.take_damage(amount, player.global_position, head, impacts[target] / amount)
			_report(not target.is_alive(), head)
		elif target.team == Armor.Team.ENEMY and target.take_bullet(amount, player.global_position, impacts[target]):
			_report(not target.alive)


## O foguete sai do tubo em direção ao que está no centro da mira.
func _launch_rocket() -> void:
	var eye := player.camera.global_position
	var goal := eye + _shot_dir() * RANGE
	var hit := _ray(eye, goal)
	if hit:
		goal = hit.position
	var from := gun.muzzle.global_position
	# Encostado em algo, sai dos olhos: do tubo, o foguete nasceria do outro lado.
	if eye.distance_to(goal) < 3.0 or _ray(eye, from):
		from = eye
	var rocket := Shell.launch(from, from.direction_to(goal) * ROCKET_SPEED, gun.damage, player, Shell.Kind.ROCKET)
	rocket.radius = ROCKET_RADIUS
	rocket.splash = ROCKET_SPLASH
	rocket.thin_trail()
	rocket.landed.connect(_report_all)


## Avisa na tela e no som o que o tiro acertou.
func _report(killed: bool, head := false) -> void:
	Sfx.play("kill" if killed else "hit", -8.0, 0.0)
	hit_enemy.emit(killed, head)


func _report_all(kills: Array[bool]) -> void:
	for killed in kills:
		_report(killed)


func _animate(delta: float, moving: float) -> void:
	var sprint := player.sprinting and not reloading and hands_free()
	_sprint_amount = move_toward(_sprint_amount, 1.0 if sprint else 0.0, delta * 6.0)
	var aim := smoothstep(0.0, 1.0, aim_amount)
	var look := Vector2(player.yaw, player.pitch)
	var turn := Vector2(wrapf(look.x - _last_look.x, -PI, PI), look.y - _last_look.y)
	_last_look = look
	var speed := turn / maxf(delta, 0.001)
	_sway = _sway.lerp((speed * 0.008).limit_length(0.036), 1.0 - exp(-12.0 * delta))

	_breath += delta * 1.8
	if player.is_on_floor():
		_bob_t += delta * moving * 1.55
	var stride := clampf(moving / 5.0, 0.0, 1.4) if player.is_on_floor() else 0.0
	var bob := Vector3(cos(_bob_t), -absf(sin(_bob_t)), sin(_bob_t * 2) * 0.36) * stride * 0.012
	bob.y += sin(_breath) * 0.0025
	var drift := (bob + Vector3(_sway.x, -_sway.y, 0)) * (1.0 - aim)

	var t := reload_progress() if reloading else _lower_from
	var cycle := 1.0 - _cooldown / gun.interval
	_motion.pose(gun, delta, t, cycle, _kick)
	gun.visible = not scoped()
	var swap := clampf(_swap_t / SWAP_TIME, 0.0, 1.0)
	var lower := smoothstep(0, 0.5, minf(swap, 1.0 - swap))
	var elapsed := THROW_TIME - _throw_t if _throw_t > 0 else 0.0
	lower = maxf(lower, smoothstep(0, 0.14, elapsed) - smoothstep(0.32, THROW_TIME, elapsed))

	var base := gun.hip_pos.lerp(gun.aim_pos, aim).lerp(gun.sprint_pos, _sprint_amount)
	var kick := _kick * lerpf(1.0, 0.32, aim)
	position = base + drift + _motion.offset + Vector3(0.095 * lower, -0.46 * lower,
		kick * 0.044)
	rotation = _motion.tilt + Vector3(
		kick * lerpf(0.079, 0.014, aim) - 0.3 * _sprint_amount - 0.64 * lower,
		0.75 * _sprint_amount + drift.x * 0.55 + kick * _kick_side * 0.014,
		0.15 * _sprint_amount - 0.32 * lower + drift.x + kick * _kick_side * 0.042)
	_motion.finish(transform, elapsed, THROW_RELEASE, THROW_ORIGIN, not _thrown)
