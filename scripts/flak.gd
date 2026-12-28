class_name Flak
extends CrewedGun
## Canhão antiaéreo duplo: rajadas de balas lentas o bastante para se desviar.

const BURST := 8
const INTERVAL := 0.11
const SPREAD := 0.014

var _burst := 0
var _shot_cd := 0.0
var _barrel := 1.0


func _ready() -> void:
	max_health = 170.0
	directional = false
	bulletproof = false
	soft = true
	reload_time = 3.4
	shell_damage = 12.0
	shell_speed = 135.0
	turn_rate = 1.5
	pitch_rate = 1.3
	pitch_min = -0.2
	pitch_max = 1.45
	# O artilheiro vai sentado; o municiador, na plataforma ao lado.
	seats = [Vector3(0, 0.14, 0.8), Vector3(1.3, 0.45, 0.8)]
	seat_speed = 4.0
	carries = true
	super()


func fire() -> bool:
	if not alive or not manned() or reload_left > 0.0:
		return false
	reload_left = reload_time
	_burst = BURST
	return true


func _physics_process(delta: float) -> void:
	super(delta)
	_shot_cd -= delta
	if not manned():
		_burst = 0
	if _burst > 0 and _shot_cd <= 0.0:
		_shot_cd = INTERVAL
		_burst -= 1
		_barrel = -_barrel
		var from := gun.global_transform * Vector3(_barrel * 0.35, 0, -0.5)
		var dir := (barrel_dir() + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * SPREAD).normalized()
		Shell.launch(from, dir * shell_speed, shell_damage, self, Shell.Kind.FLAK)
		Fx.root.flash(gun.global_transform * Vector3(_barrel * 0.35, 0, -2.6))
		Sfx.play_at("machine_gun", from, 5.0, 400.0)


func _build() -> void:
	var paint := Color(0.36, 0.38, 0.3)
	var dark := Color(0.18, 0.19, 0.18)
	Kit.cylinder(model, 1.3, 1.6, 0.35, Vector3(0, 0.17, 0), dark, Vector3.ZERO, 10)
	for i in 4:
		Kit.box(model, Vector3(0.3, 0.16, 1.6), Basis(Vector3.UP, i * PI / 2.0 + 0.4) * Vector3(0, 0.1, 1.9), dark, Vector3(0, i * PI / 2.0 + 0.4, 0))
	turret.position = Vector3(0, 0.5, 0)
	Kit.box(turret, Vector3(1.9, 0.25, 1.9), Vector3(0, 0, 0.1), paint)
	# Assento do artilheiro e estribo do municiador
	Kit.box(turret, Vector3(0.16, 0.35, 0.16), Vector3(0, 0.25, 0.85), dark)
	Kit.box(turret, Vector3(0.5, 0.08, 0.46), Vector3(0, 0.44, 0.85), dark)
	Kit.box(turret, Vector3(0.46, 0.4, 0.07), Vector3(0, 0.66, 1.1), dark)
	Kit.box(turret, Vector3(0.85, 0.08, 0.95), Vector3(1.3, -0.09, 0.8), dark)
	Kit.box(turret, Vector3(0.34, 0.3, 0.5), Vector3(0.78, 0.28, 0.75), paint)
	for s: float in [-1.0, 1.0]:
		Kit.box(turret, Vector3(0.14, 1.1, 0.8), Vector3(s * 0.75, 0.6, 0), paint)
		Kit.box(turret, Vector3(0.85, 1.2, 0.07), Vector3(s * 0.95, 0.75, -0.75), paint, Vector3(-0.15, s * -0.3, 0))
	gun.position = Vector3(0, 0.95, 0)
	Kit.box(gun, Vector3(1.2, 0.3, 0.7), Vector3(0, 0, 0.1), dark)
	for s: float in [-0.35, 0.35]:
		Kit.cylinder(gun, 0.05, 0.07, 2.4, Vector3(s, 0, -1.4), dark, Vector3(-PI / 2.0, 0, 0), 7)
		Kit.cylinder(gun, 0.1, 0.07, 0.25, Vector3(s, 0, -2.6), paint, Vector3(-PI / 2.0, 0, 0), 7)
	muzzle.position = Vector3(0, 0, -2.8)
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.6, 1.9, 1.7)
	Kit.collider(self, shape, Vector3(0, 0.95, -0.45))
	_shield = get_child(-1)
	var base := BoxShape3D.new()
	base.size = Vector3(2.6, 0.4, 2.6)
	Kit.collider(self, base, Vector3(0, 0.2, 0))
