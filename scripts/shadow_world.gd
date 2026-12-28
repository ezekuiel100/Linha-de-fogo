class_name ShadowWorld
extends World
## Depósito de comunicações. O portão dá para o pátio central e as brechas
## laterais dão acesso aos terminais por trás dos contêineres.

const WEST := Vector3(-19, 0, 2)
const EAST := Vector3(19, 0, -19)
const EXIT := Vector3(-8, 0, 46)
const STEEL := Color("435763")
const RUST := Color("944c38")
const CONCRETE := Color("838780")
const GREEN := Color("54ffaf")

var terminals: Array[Vector3] = []
var screens: Array[MeshInstance3D] = []
var alarm_lights := Node3D.new()


func _configure() -> void:
	half = 86
	limit = 57
	player_spawn = Vector3(0, 0, 51)
	dirt = Color("454c49")
	mountains = Color("454957")


func _tint(_normal: Vector3, center: Vector3) -> Color:
	if absf(center.x) < 6 or (absf(center.x) < 29 and absf(center.z) < 27):
		return Color("63676a")
	return dirt


func _build() -> void:
	add_child(alarm_lights)
	alarm_lights.hide()
	# Muro externo e duas entradas para veículos.
	var walls := Kit.body(self, Vector3.ZERO)
	for s: float in [-1, 1]:
		for z: float in [-28, 28]:
			Kit.solid_box(walls, Vector3(25, 3, 0.5), Vector3(17.5 * s, 1.5, z), CONCRETE)
			Night.beacon(self, Vector3(5.3 * s, 3.1, z), ACCENT)
		for z: float in [-12, 12]:
			Kit.solid_box(walls, Vector3(0.5, 3, 17), Vector3(30 * s, 1.5, z), CONCRETE)
		for z: float in [-23, 0, 23]:
			_container(Vector3(38 * s, 0, z), PI / 2, STEEL)
			_crates(Vector3(34 * s, 0, z + 3), 3)
		_container(Vector3(12 * s, 0, 35), 0, RUST)
		_container(Vector3(10 * s, 0, 14), PI / 2, STEEL)
		_container(Vector3(17 * s, 0, -7), 0, RUST)
		_crates(Vector3(13 * s, 0, -4), 3)
		_crates(Vector3(24 * s, 0, 12), 4)
		_sandbags(Vector3(4 * s, 0, 21), 0, 4)
	for z in range(-35, 40, 5):
		Kit.box(self, Vector3(0.14, 0.01, 2.4), Vector3(0, 0, z), CONCRETE)
	_tower(Vector3(8, 0, 24))
	Night.light(self, Vector3(6, 4, 26), ACCENT, 12, 2.5)
	_truck(Vector3(-5, 0, -11), -0.15)
	_truck(Vector3(19, 0, 15), PI)
	_container(Vector3(-17, 0, -20), 0, STEEL)
	_ammo_crate(Vector3(-14, 0, 33))
	_relay(WEST)
	_relay(EAST)
	_truck(EXIT + Vector3(0, 0, -4.5), 0)
	# Porta traseira e degrau do caminhão de extração.
	Kit.box(self, Vector3(1.65, 1.4, 0.05), EXIT + Vector3(0, 1.78, -1.78), STEEL.darkened(0.6))
	Kit.box(self, Vector3(1.75, 0.12, 0.35), EXIT + Vector3(0, 0.65, -1.6), METAL)
	for side: float in [-1, 1]:
		Kit.box(self, Vector3(0.07, 1.4, 0.08), EXIT + Vector3(side * 0.85, 1.78, -1.74), METAL)
		Night.beacon(self, EXIT + Vector3(side * 0.8, 0.93, -1.72), GREEN)
	for x: float in [-1.5, 1.5]:
		Night.beacon(self, EXIT + Vector3(x, 0.1, 0), GREEN)
	Night.light(self, EXIT + Vector3.UP, GREEN, 5, 1.6)


## Abrigo aberto à frente e dos lados, com parabólica e painel de dados.
func _relay(pos: Vector3) -> void:
	var b := Kit.body(self, pos)
	Kit.solid_box(b, Vector3(8, 3.4, 0.35), Vector3(0, 1.7, -2), CONCRETE)
	Kit.solid_box(b, Vector3(8.5, 0.25, 5), Vector3(0, 3.4, 0.3), STEEL)
	for x: float in [-3.8, 3.8]:
		Kit.solid_box(b, Vector3(0.24, 3.4, 0.24), Vector3(x, 1.7, 2.4), METAL)
	Kit.cylinder(b, 0.16, 0.42, 2, Vector3(0, 4.5, 0), METAL)
	var dish := Node3D.new()
	b.add_child(dish)
	dish.position = Vector3(0, 5.6, 0)
	dish.rotation = Vector3(0.8, -signf(pos.x) * 0.65, 0)
	Kit.cylinder(dish, 2.2, 0.55, 0.7, Vector3.ZERO, CONCRETE, Vector3.ZERO, 16)
	Kit.cylinder(dish, 0.05, 0.1, 1.6, Vector3(0, 1, 0), STEEL)
	Night.beacon(dish, Vector3(0, 1.8, 0), Color.RED)
	Night.light(b, Vector3(0, 2.9, 1.2), Color("9bdcff"), 6, 1.4)
	Night.light(alarm_lights, pos + Vector3(0, 2.6, 2.7), Color.RED, 10, 5)
	Kit.solid_box(b, Vector3(1.5, 2, 0.8), Vector3(0, 1, 0), STEEL)
	var screen := Kit.box(b, Vector3(1.2, 0.7, 0.04), Vector3(0, 1.4, 0.42), METAL)
	screen.material_override = Kit.mat(Color("0e263a"), 0.3)
	screens.append(screen)
	for i in 4:
		var line := Kit.box(b, Vector3(0.9 - i * 0.15, 0.04, 0.02), Vector3(-i * 0.075, 1.58 - i * 0.12, 0.45), Color.WHITE)
		line.material_override = Kit.mat(Color("80ddff"), 1.5)
	Kit.box(b, Vector3(1.3, 0.1, 0.45), Vector3(0, 0.93, 0.58), CONCRETE)
	for i in 3:
		Kit.box(b, Vector3(1, 0.02, 0.065), Vector3(0, 0.99, 0.49 + i * 0.1), STEEL)
	terminals.append(pos + Vector3(0, 1.4, 0.52))


func _define_enemies() -> void:
	enemy_spawns = [
		{"pos": Vector3(8, 4.1, 24), "tower": true, "route": []},
		{"pos": Vector3(-6, 0.1, 18), "tower": false, "route": [Vector3(6, 0, 18), Vector3(-17, 0, 18)]},
		{"pos": Vector3(-11, 0.1, 7), "tower": false, "route": [Vector3(-24, 0, 7), Vector3(-7, 0, 7)]},
		{"pos": Vector3(5, 0.1, 2), "tower": false, "route": [Vector3(5, 0, -22), Vector3(5, 0, 9)]},
		{"pos": Vector3(-19, 0.1, -14), "tower": false, "route": [Vector3(-10, 0, -14), Vector3(-25, 0, -14)]},
		{"pos": Vector3(22, 0.1, -12), "tower": false, "route": [Vector3(9, 0, -12), Vector3(24, 0, -12)]},
		{"pos": Vector3(23, 0.1, 8), "tower": false, "route": [Vector3(23, 0, -3), Vector3(23, 0, 9)]},
	]
