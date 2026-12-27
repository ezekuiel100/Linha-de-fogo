class_name Sam
extends Armor
## Lançador de mísseis antiaéreos. Só trava o alvo enquanto o radar do local funcionar.

## Contra jatos, os mísseis precisam ser mais rápidos.
var missile_speed := 62.0
var missile_turn := 1.25


func _ready() -> void:
	max_health = 170.0
	directional = false
	bulletproof = false
	soft = true
	reload_time = 9.0
	shell_damage = 210.0
	turn_rate = 0.9
	pitch_min = 0.35
	pitch_max = 1.2
	super()


## Quem dispara é o SamAI, que tem o alvo.
func fire() -> bool:
	return false


func launch(target: Aircraft) -> void:
	reload_left = reload_time
	var m := Missile.fire_at(muzzle.global_position, barrel_dir(), target, shell_damage, self)
	m.cruise = missile_speed
	m.thrust = missile_speed * 0.73
	m.turn = missile_turn
	m.proximity = maxf(4.0, missile_speed / 30.0)
	Fx.root.muzzle_blast(muzzle.global_position, -barrel_dir())
	Sfx.play_at("rocket", muzzle.global_position, 8.0, 500.0)


func _build() -> void:
	var paint := Color(0.36, 0.38, 0.3)
	var dark := Color(0.18, 0.19, 0.18)
	Kit.box(model, Vector3(2.4, 0.5, 4.4), Vector3(0, 0.75, 0), paint)
	for x: float in [-1.1, 1.1]:
		for z: float in [-1.4, 1.4]:
			Kit.cylinder(model, 0.45, 0.45, 0.35, Vector3(x, 0.45, z), dark, Vector3(0, 0, PI / 2.0), 9)
	turret.position = Vector3(0, 1.1, 0.4)
	Kit.cylinder(turret, 0.7, 0.8, 0.3, Vector3(0, 0, 0), dark, Vector3.ZERO, 9)
	gun.position = Vector3(0, 0.6, 0)
	Kit.box(gun, Vector3(0.5, 0.5, 1.2), Vector3(0, -0.1, 0.1), dark)
	for x: float in [-0.75, 0.75]:
		Kit.box(gun, Vector3(0.16, 0.16, 2.6), Vector3(x, 0, -0.4), paint)
		Kit.cylinder(gun, 0.16, 0.16, 2.6, Vector3(x, 0.24, -0.5), Color(0.8, 0.78, 0.7), Vector3(-PI / 2.0, 0, 0), 8)
		Kit.cylinder(gun, 0.0, 0.16, 0.5, Vector3(x, 0.24, -2.05), Color(0.65, 0.1, 0.08), Vector3(-PI / 2.0, 0, 0), 8)
	muzzle.position = Vector3(0, 0.3, -2.6)
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.6, 2.4, 4.4)
	Kit.collider(self, shape, Vector3(0, 1.2, 0))
