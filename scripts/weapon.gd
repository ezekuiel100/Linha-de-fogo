class_name Weapon
extends Node3D
## Mãos do jogador: tiro, recarga, mira, troca de arma e granadas.

signal hit_enemy(killed: bool, headshot: bool)

const RANGE := 300.0
const SWAP_TIME := 0.4
const THROW_TIME := 0.55
## Momento do arremesso em que a granada sai da mão.
const THROW_RELEASE := 0.2
const THROW_SPEED := 15.0
const MAX_GRENADES := 3

var player: Player
var guns: Array[Gun] = []
var gun: Gun
var grenades := MAX_GRENADES
var aim_amount := 0.0
var spread := 0.01
var reloading := false
var ammo: int:
	get: return gun.ammo
var reserve: int:
	get: return gun.reserve

var _cooldown := 0.0
var _reload_t := 0.0
var _swap_t := 0.0
var _next: Gun
var _throw_t := 0.0
var _thrown := true
var _kick := 0.0
var _bob_t := 0.0
var _dry := false
var _latched := false
var _sway := Vector2.ZERO
var _last_look := Vector2.ZERO
var _sprint_amount := 0.0


func _ready() -> void:
	guns = [Gun.rifle(), Gun.pistol()]
	for g in guns:
		g.visible = false
		add_child(g)
	gun = guns[0]
	gun.visible = true
	position = gun.hip_pos


func busy_aiming() -> bool:
	return Input.is_action_pressed("aim") or Input.is_action_pressed("fire")


func hands_free() -> bool:
	return _swap_t <= 0.0 and _throw_t <= 0.0


func is_full() -> bool:
	return grenades == MAX_GRENADES and guns.all(func(g: Gun) -> bool: return g.is_full())


func refill() -> void:
	for g in guns:
		g.reserve = g.max_reserve
		if not (g == gun and reloading):
			g.ammo = g.mag_size
	grenades = MAX_GRENADES
	Sfx.play("reload", -4.0)


func select(index: int) -> void:
	if not hands_free() or guns[index] == gun:
		return
	reloading = false
	_next = guns[index]
	_swap_t = SWAP_TIME
	Sfx.play("swap", -6.0)


func _process(delta: float) -> void:
	if not player.alive or player.seat or player.vehicle:
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_update_hands(delta)

	var aiming := Input.is_action_pressed("aim") and hands_free() and not reloading and not player.sprinting
	aim_amount = move_toward(aim_amount, 1.0 if aiming else 0.0, delta * 6.5)

	if reloading:
		_reload_t += delta
		if _reload_t >= gun.reload_time:
			var take := mini(gun.mag_size - gun.ammo, gun.reserve)
			gun.ammo += take
			gun.reserve -= take
			reloading = false
	elif hands_free() and Input.is_action_just_pressed("reload"):
		_start_reload()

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
	if not player.is_on_floor():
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
	elif Input.is_action_just_pressed("grenade") and hands_free() and grenades > 0:
		reloading = false
		grenades -= 1
		_throw_t = THROW_TIME
		_thrown = false
		Sfx.play("throw", -4.0)

	if _swap_t > 0.0:
		_swap_t -= delta
		if _next and _swap_t <= SWAP_TIME / 2.0:
			gun.visible = false
			gun = _next
			gun.visible = true
			_next = null
	if _throw_t > 0.0:
		_throw_t -= delta
		if not _thrown and _throw_t <= THROW_TIME - THROW_RELEASE:
			_thrown = true
			_throw_grenade()


func _throw_grenade() -> void:
	var cam := player.camera
	var from := cam.global_position + cam.global_basis * Vector3(-0.2, -0.05, -0.55)
	# Encostado numa parede, a granada sairia do outro lado dela.
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, from, Game.LAYER_WORLD)
	if cam.get_world_3d().direct_space_state.intersect_ray(q):
		from = cam.global_position
	var g := Grenade.new()
	g.position = from
	g.linear_velocity = -cam.global_basis.z * THROW_SPEED + Vector3.UP * 2.6 + player.velocity * 0.4
	g.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	g.exploded.connect(func(kills: Array[bool]) -> void:
		for killed in kills:
			Sfx.play("kill" if killed else "hit", -8.0, 0.0)
			hit_enemy.emit(killed, false))
	Fx.root.add_child(g)


func _start_reload() -> void:
	if reloading or gun.ammo == gun.mag_size or gun.reserve <= 0:
		return
	reloading = true
	_reload_t = 0.0
	# O som tem a duração da recarga do fuzil; nas outras armas, acelera junto.
	Sfx.play("reload", 0.0, 0.0, 2.1 / gun.reload_time)


func _fire() -> void:
	_cooldown = gun.interval
	gun.ammo -= 1
	var cam := player.camera
	var from := cam.global_position
	var angle := randf() * TAU
	var r := sqrt(randf()) * spread
	var dir := (cam.global_basis * Vector3(cos(angle) * r, sin(angle) * r, -1.0)).normalized()
	var to := from + dir * RANGE
	var q := PhysicsRayQueryParameters3D.create(from, to, Game.LAYER_SIGHT | Game.LAYER_ENEMY | Game.LAYER_VEHICLE)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		to = hit.position
		if hit.collider is Enemy:
			var enemy: Enemy = hit.collider
			var head := enemy.is_head(hit.position)
			var plated := enemy.is_plated(player.global_position, head)
			enemy.take_damage(gun.damage * (gun.head_mult if head else 1.0), player.global_position, head)
			Fx.root.impact(to, hit.normal, Color(1.0, 0.8, 0.4) if plated else Color(0.5, 0.08, 0.06), false)
			Sfx.play_at("ping" if plated else "body", to)
			var killed := not enemy.is_alive()
			Sfx.play("kill" if killed else "hit", -8.0, 0.0)
			hit_enemy.emit(killed, head)
		elif hit.collider is Armor:
			# Blindagem só solta faísca; equipamento comum estraga aos poucos.
			Fx.root.impact(to, hit.normal, Color(1.0, 0.8, 0.4), false)
			Sfx.play_at("ping", to, -6.0)
			if hit.collider.team == Armor.Team.ENEMY and hit.collider.take_bullet(gun.damage * 0.2, player.global_position):
				var broken: bool = not hit.collider.alive
				Sfx.play("kill" if broken else "hit", -8.0, 0.0)
				hit_enemy.emit(broken, false)
		else:
			Fx.root.impact(to, hit.normal, World.dirt)
			Sfx.play_at("impact", to, -4.0)
			# A bala batendo também faz barulho: serve para distrair com a pistola.
			get_tree().call_group("enemies", "hear", to, 7.0)

	if gun.flash:
		Fx.root.tracer(gun.muzzle.global_position, to, Color(1.0, 0.85, 0.5))
		Fx.root.flash(gun.muzzle.global_position)
	Sfx.play(gun.sound, -5.0)
	get_tree().call_group("enemies", "hear", player.global_position, gun.noise)

	_kick = 1.0
	spread += lerpf(gun.bloom.x, gun.bloom.y, aim_amount)
	var strength := gun.kick * lerpf(1.0, 0.65, aim_amount) * (0.75 if player.crouching else 1.0)
	player.recoil += Vector2(randf_range(-0.006, 0.006), 0.013) * strength
	player.pitch = clampf(player.pitch + 0.0035 * strength, -1.5, 1.5)


func _animate(delta: float, moving: float) -> void:
	_sprint_amount = move_toward(_sprint_amount, 1.0 if player.sprinting else 0.0, delta * 5.0)
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-16.0 * delta))
	var ease_aim := smoothstep(0.0, 1.0, aim_amount)

	var look := Vector2(player.yaw, player.pitch)
	var turn := Vector2(wrapf(look.x - _last_look.x, -PI, PI), look.y - _last_look.y)
	_last_look = look
	_sway = _sway.lerp((turn * 0.6).limit_length(0.05), 1.0 - exp(-10.0 * delta))

	if player.is_on_floor():
		_bob_t += delta * moving * 1.55
	var bob_size := clampf(moving / 5.0, 0.0, 1.4) * lerpf(0.011, 0.0015, ease_aim)
	var bob := Vector3(cos(_bob_t) * bob_size, -absf(sin(_bob_t)) * bob_size, 0)

	var dip := 0.0
	var out := 0.0
	if reloading:
		var t := _reload_t / gun.reload_time
		dip = sin(clampf(t, 0.0, 1.0) * PI)
		out = smoothstep(0.1, 0.35, t) - smoothstep(0.45, 0.62, t)
	gun.mag.position.y = -0.3 * out
	gun.left_arm.position.y = -0.26 * out

	# Trocar de arma ou arremessar baixa as mãos e depois as levanta.
	var lower := sin(clampf(_swap_t / SWAP_TIME, 0.0, 1.0) * PI)
	lower = maxf(lower, sin(clampf(_throw_t / THROW_TIME, 0.0, 1.0) * PI) * 0.7)

	var base := gun.hip_pos.lerp(gun.aim_pos, ease_aim).lerp(gun.sprint_pos, _sprint_amount)
	position = base + bob + Vector3(_sway.x, -_sway.y, 0) * (1.0 - ease_aim * 0.8) \
		+ Vector3(0, -0.05 * dip - 0.32 * lower, _kick * lerpf(0.045, 0.02, ease_aim))
	rotation = Vector3(
		_kick * lerpf(0.05, 0.006, ease_aim) + 0.35 * dip - 0.3 * _sprint_amount - 0.5 * lower,
		0.75 * _sprint_amount + _sway.x * 0.8,
		0.45 * dip + 0.15 * _sprint_amount)
