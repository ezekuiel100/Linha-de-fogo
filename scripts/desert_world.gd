class_name DesertWorld
extends World
## Deserto: acampamento inimigo no centro e zona de pouso a oeste.

const CAMP := Vector2(0, -20)
## Zona de pouso do helicóptero: o terreno é aplainado em volta.
const LANDING := Vector2(-54, -6)
const LANDING_HEIGHT := 0.7
const SOUTH_STOP := Vector2(4.4, 60)
const ROAD_START := Vector2(4.4, 69)
var _south_route := false

## Pontos da missão (lidos por desert_mission.gd).
var radio_point := Vector3.ZERO
var docs_point := Vector3.ZERO
var docs: Node3D

var _mast: StaticBody3D
var _cabinet: StaticBody3D


func _configure() -> void:
	dirt = SAND_DARK
	weak_sandbags = true
	# Evita sobreposição de arestas na malha de navegação da infantaria.
	# Com 0,5 a malha fecha as portas das casas, e ninguém entra nem sai.
	nav_cell = 0.4
	nav_radius = 0.4
	player_spawn = Vector3(0, 0, 60)
	_south_route = Game.operation != null and Game.operation.route == Game.Plan.Route.FERRY
	if _south_route and Game.operation.drive:
		player_spawn = Vector3(ROAD_START.x, 0, ROAD_START.y)
	if Game.operation and Game.operation.route == Game.Plan.Route.HELI:
		player_spawn = Vector3(LANDING.x + 4, 0, LANDING.y)
	_noise.seed = 11
	_noise.frequency = 0.035


func _build() -> void:
	_build_camp()
	_build_approach()
	_grass(LANDING, 5.0, Color("997637"))
	if not weather.is_empty():
		for p: Vector3 in [Vector3(-21, 4.9, 2.5), Vector3(21, 4.9, 0.5)]:
			Night.beacon(self, p, ACCENT)
			Night.light(self, p, ACCENT, 13.0, 5.0)
		Night.light(self, Vector3(-10, 1.3, -18), Color("ff8e42"), 9.0, 3.0)
		Night.light(_cabinet, Vector3(0, 1.6, 0.6), ACCENT, 6.0, 1.5)


func height(x: float, z: float) -> float:
	var camp_dist := Vector2(x, z).distance_to(CAMP)
	var h := (_noise.get_noise_2d(x, z) + 0.25) * 3.2 * smoothstep(30.0, 48.0, camp_dist)
	var edge := maxf(absf(x), absf(z))
	h += smoothstep(66.0, 96.0, edge) * (13.0 + _noise.get_noise_2d(x * 2.0, z * 2.0) * 12.0)
	# A pista de terra sobe suavemente até a passagem entre as dunas. A faixa
	# inclui os vértices vizinhos, para as rodas assentarem nos triângulos do piso.
	if _south_route and z > 48:
		var away := maxf(absf(x - SOUTH_STOP.x), maxf(58 - z, z - 76))
		var road := 0.75 + maxf(z - SOUTH_STOP.y, 0.0) * 0.065
		h = lerpf(road, h, smoothstep(4.5, 10.0, away))
	return lerpf(LANDING_HEIGHT, h, smoothstep(9.0, 18.0, Vector2(x, z).distance_to(LANDING)))


func mast_base() -> Vector3:
	return _mast.global_position


func drop_mast() -> void:
	var burnt := Color(0.13, 0.12, 0.11)
	var wreck := Kit.body(self, _cabinet.position)
	Kit.solid_box(wreck, Vector3(1.2, 0.45, 0.6), Vector3(0.05, 0.2, 0), burnt, Vector3(0.05, 0.12, 0.06))
	for i in 5:
		Kit.box(wreck, Vector3(0.5, 0.06, 0.35), Vector3(cos(i * 1.9) * 1.3, 0.05, sin(i * 1.9) * 1.1 + 0.4),
			burnt.lightened(i * 0.04), Vector3(0.1 * i, i * 1.3, 0.12))
	_cabinet.queue_free()
	_mast.collision_layer = 0
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(_mast, "rotation", Vector3(-PI / 2.0 - 0.02, 0.0, 0.05), 2.1) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		Sfx.play_at("explosion", _mast.global_position + Vector3(0, 0, -6), -4.0, 200.0)
		for i in 5:
			Fx.root.impact(_mast.global_position + Vector3(0, 0, -2.0 - i * 2.4), Vector3.UP, SAND))


func _build_camp() -> void:
	_house(Vector3(-13, 0, -31), 0.0, 9.0, 7.0)
	_docs_table(_house(Vector3(13, 0, -33), -0.25, 8.0, 6.5))
	_house(Vector3(17, 0, -14), -PI / 2.0, 7.0, 6.0)

	_tent(Vector3(-17, 0, -15), PI / 2.0)
	_tent(Vector3(-17, 0, -8), PI / 2.0)

	_tower(Vector3(-21, 0, 1))
	_tower(Vector3(21, 0, -1))

	# Sacos de areia na entrada e no pátio.
	_sandbags(Vector3(-9, 0, 4), 0.1, 6.0)
	_sandbags(Vector3(9, 0, 4), -0.1, 6.0)
	_sandbags(Vector3(-3, 0, -9), 0.0, 4.0)
	_sandbags(Vector3(6, 0, -12), PI / 2.0, 4.0)
	_sandbags(Vector3(-6, 0, -20), PI / 2.0, 4.0)

	_container(Vector3(4, 0, -24), 0.35, Color(0.62, 0.3, 0.2))
	_container(Vector3(-26, 0, -24), PI / 2.0, Color(0.25, 0.4, 0.44))
	_truck(Vector3(8, 0, -4), 0.8)

	_crates(Vector3(-2, 0, -15), 3)
	_crates(Vector3(11, 0, -20), 4)
	_crates(Vector3(-11, 0, -3), 3)
	_crates(Vector3(0, 0, -36), 4)

	_ammo_crate(Vector3(-9, 0, -12))
	_ammo_crate(Vector3(4, 0, -31))

	_radio_station(Vector3(-3, 0, -29))

	# Fogueira
	for i in 7:
		var a := TAU * i / 7.0
		Kit.box(self, Vector3(0.35, 0.25, 0.3), Vector3(-10 + cos(a) * 0.7, 0.1, -18 + sin(a) * 0.7), STONE, Vector3(0, a, 0))
	Kit.cylinder(self, 0.0, 0.32, 0.8, Vector3(-10, 0.4, -18), Color.ORANGE, Vector3.ZERO, 5).material_override = Kit.mat(Color(1.0, 0.45, 0.1), 3.0)


func _build_approach() -> void:
	# Cobertura entre o ponto de partida e o acampamento.
	for p: Vector2 in [Vector2(-5, 46), Vector2(8, 38), Vector2(-14, 32), Vector2(3, 25), Vector2(18, 24),
			Vector2(-9, 17), Vector2(9, 15), Vector2(-24, 16), Vector2(28, 12)]:
		var s := _rng.randf_range(1.1, 1.9)
		Kit.rock(self, ground(p.x, p.y, s * 0.35), Vector3(s * 1.3, s, s), STONE.lightened(_rng.randf() * 0.12), _rng)
	# Na rota sul, deixe a caixa no acostamento, fora do caminho das rodas.
	_ammo_crate(ground(0 if _south_route else 3, 56))
	_wall_ruin(ground(-20, 24), 0.3)
	_wall_ruin(ground(14, 30), -0.5)

	# Cobertura no caminho da fuga e em volta da zona de pouso.
	for p: Vector2 in [Vector2(-33, -14), Vector2(-35, 1), Vector2(-41, -19), Vector2(-42, 7),
			Vector2(-44, -9), Vector2(-52, 6), Vector2(-49, -18), Vector2(-62, -16)]:
		var s := _rng.randf_range(1.1, 1.7)
		Kit.rock(self, ground(p.x, p.y, s * 0.35), Vector3(s * 1.4, s, s), STONE.lightened(_rng.randf() * 0.12), _rng)
	_wall_ruin(ground(-42.5, -2), PI / 2.0)
	_ammo_crate(ground(-59, 3))

	for i in 70:
		var x := _rng.randf_range(-72, 72)
		var z := _rng.randf_range(-72, 72)
		if Vector2(x, z).distance_to(CAMP) < 34.0 or Vector2(x, z).distance_to(Vector2(0, 60)) < 7.0 \
				or Vector2(x, z).distance_to(LANDING) < 14.0:
			continue
		if _south_route and absf(x - SOUTH_STOP.x) < 4 and z >= 40:
			continue
		if i % 3 == 0:
			_cactus(ground(x, z, -0.1))
		else:
			var s := _rng.randf_range(0.3, 1.5)
			Kit.rock(self, ground(x, z, s * 0.25), Vector3(s * 1.2, s * 0.9, s), STONE.darkened(_rng.randf() * 0.12), _rng)


func _define_enemies() -> void:
	enemy_spawns = [
		{"pos": Vector3(-21, 4.1, 1), "tower": true, "route": []},
		{"pos": Vector3(21, 4.1, -1), "tower": true, "route": [], "kind": Enemy.Kind.SNIPER},
		{"pos": Vector3(-4, 0.1, 7), "tower": false, "route": [Vector3(-14, 0, 8), Vector3(-2, 0, 7)]},
		{"pos": Vector3(4, 0.1, 7), "tower": false, "route": [Vector3(14, 0, 8), Vector3(2, 0, 7)]},
		{"pos": Vector3(0, 0.1, -4), "tower": false, "route": [Vector3(0, 0, -5), Vector3(-7, 0, -8), Vector3(2, 0, -18)]},
		{"pos": Vector3(-11, 0.1, -16), "tower": false, "route": []},
		{"pos": Vector3(12, 0.1, -9), "tower": false, "route": [Vector3(12, 0, -9), Vector3(9, 0, -16), Vector3(12, 0, -26)]},
		# O oficial guarda os documentos dentro da casa, e o blindado ronda a antena.
		{"pos": Vector3(13.5, 0.1, -32.5), "tower": false, "route": [], "kind": Enemy.Kind.OFFICER},
		{"pos": Vector3(0, 0.1, -32), "tower": false, "route": [Vector3(-6, 0, -26), Vector3(8, 0, -28)], "kind": Enemy.Kind.HEAVY},
		{"pos": Vector3(24, 0.1, -25), "tower": false, "route": [Vector3(24, 0, -36), Vector3(24, 0, -8)]},
	]


func _docs_table(top: Vector3) -> void:
	docs_point = top + Vector3(0, 0.12, 0)
	docs = Node3D.new()
	docs.position = top
	docs.rotation.y = -0.25
	add_child(docs)
	var paper := Color(0.93, 0.9, 0.8)
	Kit.box(docs, Vector3(0.75, 0.012, 0.5), Vector3(-0.35, 0.008, 0.05), Color(0.72, 0.66, 0.48), Vector3(0, 0.1, 0))
	Kit.box(docs, Vector3(0.24, 0.05, 0.32), Vector3(0.35, 0.027, 0.08), Color(0.62, 0.2, 0.14), Vector3(0, -0.2, 0))
	Kit.box(docs, Vector3(0.2, 0.012, 0.28), Vector3(0.36, 0.06, 0.09), paper, Vector3(0, -0.1, 0))
	Kit.box(docs, Vector3(0.2, 0.012, 0.28), Vector3(-0.3, 0.02, 0.1), paper, Vector3(0, 0.35, 0))
	# Lampião: ajuda a achar a mesa no canto escuro.
	Kit.cylinder(docs, 0.05, 0.07, 0.2, Vector3(0.7, 0.1, -0.15), Color.ORANGE).material_override = Kit.mat(Color(1.0, 0.7, 0.3), 3.0)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.7, 0.45, -0.05)
	lamp.light_color = Color(1.0, 0.75, 0.45)
	lamp.light_energy = 1.4
	lamp.omni_range = 4.5
	add_child(lamp)
	lamp.global_position = docs.to_global(lamp.position)


func _radio_station(pos: Vector3) -> void:
	var base := Kit.body(self, pos)
	Kit.solid_box(base, Vector3(1.4, 0.4, 1.4), Vector3(0, 0.2, 0), METAL)
	# Armário do rádio, com o painel virado para a entrada do acampamento.
	_cabinet = Kit.body(self, pos + Vector3(0, 0, 1.05))
	Kit.solid_box(_cabinet, Vector3(1.2, 1.5, 0.6), Vector3(0, 0.75, 0), CANVAS.darkened(0.25))
	Kit.box(_cabinet, Vector3(1.0, 0.5, 0.04), Vector3(0, 1.15, 0.31), Color(0.12, 0.13, 0.14))
	for i in 5:
		var tint := Color(0.3, 1.0, 0.4) if i % 2 == 0 else Color(1.0, 0.6, 0.15)
		Kit.box(_cabinet, Vector3(0.06, 0.06, 0.03), Vector3(-0.36 + i * 0.18, 1.28, 0.335), tint).material_override = Kit.mat(tint, 2.5)
	Kit.box(_cabinet, Vector3(0.7, 0.14, 0.03), Vector3(0, 1.05, 0.335), Color(0.35, 0.38, 0.36))
	radio_point = pos + Vector3(0, 0.6, 1.4)

	# A torre é um corpo à parte, para poder cair.
	_mast = Kit.body(self, pos + Vector3(0, 0.4, 0))
	Kit.solid_box(_mast, Vector3(0.25, 13.0, 0.25), Vector3(0, 6.3, 0), METAL)
	for i in 5:
		Kit.box(_mast, Vector3(1.5 - i * 0.2, 0.08, 0.08), Vector3(0, 4.6 + i * 1.7, 0), METAL)
	Kit.box(_mast, Vector3.ONE * 0.3, Vector3(0, 12.9, 0), Color.RED).material_override = Kit.mat(Color(1, 0.1, 0.1), 3.0)
