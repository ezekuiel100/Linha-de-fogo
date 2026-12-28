class_name AtGun
extends CrewedGun
## Canhão antitanque: não anda e cai com um tiro de tanque ou uma granada.


func _ready() -> void:
	max_health = 75.0
	directional = false
	soft = true
	reload_time = 4.2
	shell_damage = 90.0
	turn_rate = 0.55
	# De pé, atrás do escudo.
	seats = [Vector3(-0.95, 0, 1.1), Vector3(0.95, 0, 1.4)]
	super()


func _build() -> void:
	var paint := Color(0.38, 0.39, 0.33)
	var dark := Color(0.2, 0.21, 0.2)
	turret.position = Vector3(0, 0.55, 0)
	for s: float in [-1.0, 1.0]:
		Kit.cylinder(turret, 0.5, 0.5, 0.18, Vector3(s * 0.95, -0.05, 0.1), dark, Vector3(0, 0, PI / 2.0), 10)
		Kit.box(turret, Vector3(0.14, 0.14, 2.8), Vector3(s * 0.55, -0.25, 1.5), paint, Vector3(0.12, s * 0.22, 0))
		Kit.box(turret, Vector3(0.95, 1.05, 0.08), Vector3(s * 0.62, 0.55, -0.4), paint, Vector3(-0.18, s * -0.25, 0))
	Kit.box(turret, Vector3(1.8, 0.16, 0.3), Vector3(0, 0, 0.1), dark)
	gun.position = Vector3(0, 0.6, -0.2)
	Kit.box(gun, Vector3(0.3, 0.3, 1.1), Vector3(0, 0, 0.3), dark)
	Kit.cylinder(gun, 0.07, 0.09, 3.0, Vector3(0, 0, -1.6), paint, Vector3(-PI / 2.0, 0, 0), 8)
	Kit.box(gun, Vector3(0.24, 0.18, 0.3), Vector3(0, 0, -3.1), dark)
	muzzle.position = Vector3(0, 0, -3.3)
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 1.7, 1.8)
	Kit.collider(self, shape, Vector3(0, 0.85, 0))
	_shield = get_child(-1)
