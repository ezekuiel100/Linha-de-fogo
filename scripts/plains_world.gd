class_name PlainsWorld
extends World
## Planície: base aliada ao sul, linha de canhões no meio e posto de comando ao norte.

const GRASS := Color(0.4, 0.54, 0.26)
const DRY_GRASS := Color(0.62, 0.61, 0.33)
const SOIL := Color(0.45, 0.34, 0.22)
const ROAD := Color(0.6, 0.5, 0.35)
const BRICK := Color(0.6, 0.35, 0.26)

const BASE := Vector2(0, 146)
const TANK_START := Vector2(-7, 134)
const HQ := Vector2(6, -132)
## Regiões dos canhões; cada um fica no ponto com a melhor vista por perto.
const GUN_AREAS: Array[Vector2] = [Vector2(-90, -4), Vector2(-30, -34), Vector2(36, -22), Vector2(94, -44),
	Vector2(-72, -62), Vector2(20, -76)]
const GUARD_TANKS: Array[Vector2] = [Vector2(-34, -100), Vector2(74, -88)]
## O contra-ataque sai de trás das colinas do norte.
const COUNTER_TANKS: Array[Vector2] = [Vector2(-86, -140), Vector2(-30, -148), Vector2(84, -142)]
const FARMS: Array[Vector2] = [Vector2(-52, 74), Vector2(58, 80), Vector2(-110, -84), Vector2(48, -112)]

var guns: Array[Vector2] = []

## Áreas aplainadas: {center, radius, height}
var _pads: Array[Dictionary] = []


func _configure() -> void:
	half = 195.0
	limit = 162.0
	step = 3.0
	# Com 0,5 a malha fecha as portas das casas das fazendas.
	nav_cell = 0.4
	nav_radius = 0.4
	weak_sandbags = true
	player_spawn = Vector3(0, 0, 146)
	dirt = SOIL
	_noise.seed = 5
	_noise.frequency = 0.011
	_noise.fractal_octaves = 3
	sky_top = Color(0.3, 0.52, 0.78)
	sky_horizon = Color(0.86, 0.88, 0.84)
	ambient = Color(0.72, 0.76, 0.76)
	fog = Color(0.8, 0.84, 0.82)
	fog_density = 0.0016
	sun_color = Color(1.0, 0.95, 0.84)
	sun_angle = Vector3(-38, 40, 0)
	shadow_distance = 170.0
	mountains = Color(0.4, 0.5, 0.36)
	_pad(BASE, 24.0)
	_pad(HQ, 26.0)
	for p in GUN_AREAS:
		guns.append(_overlook(p, 20.0))
	for p in guns:
		_pad(p, 6.5)
	for p in FARMS:
		_pad(p, 19.0)


func _pad(center: Vector2, radius: float) -> void:
	_pads.append({"center": center, "radius": radius, "height": _hills(center.x, center.y)})


## Lugar próximo com a melhor vista do campo ao sul, de onde vem o jogador.
func _overlook(near: Vector2, reach: float) -> Vector2:
	var best := near
	var best_view := -1.0
	for ix in range(-4, 5):
		for iz in range(-4, 5):
			var p := near + Vector2(ix, iz) * reach / 4.0
			var view := _view_south(p)
			if view > best_view:
				best_view = view
				best = p
	return best


## Parte do terreno entre 30 e 110 m ao sul que se vê de um ponto, de 0 a 1.
func _view_south(from: Vector2) -> float:
	var eye := _hills(from.x, from.y) + 1.9
	var seen := 0
	for i in 7:
		var dir := Vector2.from_angle(PI / 2.0 + (i - 3) * 0.33)
		# Vai se afastando e guarda a maior inclinação que já tapou a vista.
		var horizon := -INF
		for k in range(1, 12):
			var d := k * 10.0
			var p := from + dir * d
			var ground_slope := (_hills(p.x, p.y) - eye) / d
			if k >= 3 and ground_slope + 1.8 / d > horizon:
				seen += 1
			horizon = maxf(horizon, ground_slope)
	return seen / 63.0


func _hills(x: float, z: float) -> float:
	return _noise.get_noise_2d(x, z) * 11.0


func height(x: float, z: float) -> float:
	var h := _hills(x, z)
	for p in _pads:
		var d := Vector2(x, z).distance_to(p.center)
		if d < p.radius * 1.7:
			h = lerpf(p.height, h, smoothstep(p.radius, p.radius * 1.7, d))
	var edge := maxf(absf(x), absf(z))
	return h + smoothstep(158.0, 192.0, edge) * (13.0 + _noise.get_noise_2d(x * 3.0, z * 3.0) * 16.0)


func road_x(z: float) -> float:
	return sin(z * 0.025) * 15.0


func _tint(normal: Vector3, center: Vector3) -> Color:
	if absf(center.x - road_x(center.z)) < 3.4:
		return ROAD
	for p in guns:
		if Vector2(center.x, center.z).distance_to(p) < 6.0:
			return SOIL
	var dry := clampf(_noise.get_noise_2d(center.x * 2.5 + 400.0, center.z * 2.5) * 1.8 + 0.35, 0.0, 1.0)
	return SOIL.lerp(GRASS.lerp(DRY_GRASS, dry), clampf(normal.y * 9.0 - 7.3, 0.0, 1.0))


func _build() -> void:
	_build_base()
	for p in guns:
		_gun_nest(ground(p.x, p.y))
	_build_line()
	for i in FARMS.size():
		_farm(FARMS[i], i * 0.7)
	_build_hq()
	_build_nature()


func _build_base() -> void:
	if not weather.is_empty():
		Night.light(self, ground(-6, 139, 3.5), ACCENT, 12.0, 4.5)
		for x: float in [-15, 12]:
			var p := ground(x, 128, 1.2)
			Night.beacon(self, p, ACCENT)
			Night.light(self, p, ACCENT, 7.0, 1.8)
	_tent(ground(16, 152), PI / 2.0)
	_tent(ground(16, 144), PI / 2.0)
	_truck(ground(-18, 148), 0.4)
	_crates(ground(8, 156), 4)
	_crates(ground(-10, 155), 3)
	_ammo_crate(ground(4, 150))
	_sandbags(ground(-15, 128), 0.15, 6.0)
	_sandbags(ground(12, 128), -0.15, 6.0)


## Canhão cercado por sacos de areia baixos, abertos atrás.
func _gun_nest(pos: Vector3) -> void:
	for i in 3:
		var a := (i - 1) * 0.95
		_sandbags(pos + Vector3(sin(a) * 3.6, 0, cos(a) * 3.6), a, 3.2)
	_crates(pos + Vector3(3.4, 0, -3.4), 3)


## Barreiras de aço e destroços entre os canhões: guiam o caminho e dão cobertura.
func _build_line() -> void:
	for x: float in [-122, -115, -70, -63, -56, -12, -5, 2, 9, 56, 63, 70, 116, 123]:
		_hedgehog(ground(x, 12.0 + sin(x * 0.4) * 5.0))
	for x: float in [-108, -58, 6, 62, 112]:
		_sandbags(ground(x, -12.0 + sin(x) * 6.0), sin(x) * 0.2, 7.0)
	for w: Array in [[-24, 62, 0.6], [22, 38, -1.1], [-78, 40, 2.2], [98, 24, 0.3], [-4, -74, 1.4], [84, -88, 2.6], [-60, -96, -0.5]]:
		_wrecked_tank(ground(w[0], w[1]), w[2])
	_ammo_crate(ground(-44, 82))
	_ammo_crate(ground(30, -98))


func _farm(center: Vector2, yaw: float) -> void:
	var at := func(x: float, z: float) -> Vector3:
		var p := center + Vector2(x, z).rotated(-yaw)
		return ground(p.x, p.y)
	_house(at.call(-6, -4), yaw, 9.0, 7.0)
	_barn(at.call(8, 3), yaw + PI / 2.0)
	for i in 6:
		_hay(at.call(_rng.randf_range(-14, 14), _rng.randf_range(8, 15)))
	for i in 7:
		_fence(at.call(-15 + i * 5.0, 17), yaw)
	for i in 5:
		_fence(at.call(-17.5, -6 + i * 5.0), yaw + PI / 2.0)


func _build_hq() -> void:
	var p := ground(HQ.x, HQ.y)
	_container(p + Vector3(-15, 0, 4), 0.2, Color(0.25, 0.4, 0.44))
	_container(p + Vector3(16, 0, 7), 1.3, Color(0.62, 0.3, 0.2))
	_tent(p + Vector3(17, 0, -8), 0.3)
	_truck(p + Vector3(-14, 0, -8), 2.4)
	_crates(p + Vector3(9, 0, 12), 4)
	_crates(p + Vector3(-8, 0, 13), 3)
	_sandbags(p + Vector3(-7, 0, 17), 0.1, 7.0)
	_sandbags(p + Vector3(7, 0, 17), -0.1, 7.0)
	for x: float in [-26, -19, 19, 26]:
		_hedgehog(ground(HQ.x + x, HQ.y + 24))


func _build_nature() -> void:
	for i in 26:
		var x := _rng.randf_range(-150, 150)
		var z := _rng.randf_range(-150, 125)
		if _is_free(x, z, 9.0):
			var s := _rng.randf_range(1.6, 3.2)
			Kit.rock(self, ground(x, z, s * 0.3), Vector3(s * 1.3, s, s * 1.1), Color(0.5, 0.5, 0.47).darkened(_rng.randf() * 0.15), _rng)
	# Bosques e árvores soltas
	for i in 22:
		var c := Vector2(_rng.randf_range(-148, 148), _rng.randf_range(-148, 128))
		for k in _rng.randi_range(4, 9):
			_tree_at(c + Vector2(_rng.randfn(0, 6.5), _rng.randfn(0, 6.5)))
	for i in 60:
		_tree_at(Vector2(_rng.randf_range(-158, 158), _rng.randf_range(-158, 156)))
	for i in 90:
		var x := _rng.randf_range(-155, 155)
		var z := _rng.randf_range(-155, 150)
		if _is_free(x, z, 3.0):
			_bush(ground(x, z))


## Livre de estrada, construções e posições de canhão.
func _is_free(x: float, z: float, margin: float) -> bool:
	if absf(x - road_x(z)) < 4.0 + margin:
		return false
	for p in _pads:
		if Vector2(x, z).distance_to(p.center) < p.radius + margin:
			return false
	for p: Vector2 in GUARD_TANKS + COUNTER_TANKS + [TANK_START]:
		if Vector2(x, z).distance_to(p) < 7.0 + margin:
			return false
	return true


func _define_enemies() -> void:
	for g in guns:
		_soldier(g + Vector2(-5, -4), [g + Vector2(-9, -4), g + Vector2(-3, 7)])
		_soldier(g + Vector2(5, -5), [g + Vector2(9, -5), g + Vector2(4, 8)])
	for i in [0, 2, 4]:
		_soldier((guns[i] + guns[i + 1]) / 2.0, [], Enemy.Kind.ROCKET)
	_soldier(HQ + Vector2(-9, 15), [], Enemy.Kind.ROCKET)
	_soldier(HQ + Vector2(11, 14), [], Enemy.Kind.ROCKET)
	_soldier(HQ + Vector2(0, 19), [HQ + Vector2(-14, 20), HQ + Vector2(14, 20)])
	_soldier(HQ + Vector2(-18, 0), [HQ + Vector2(-20, -10), HQ + Vector2(-20, 14)])
	_soldier(HQ + Vector2(20, 0), [HQ + Vector2(21, -10), HQ + Vector2(21, 14)], Enemy.Kind.OFFICER)


func _soldier(at: Vector2, route: Array, kind := Enemy.Kind.SOLDIER) -> void:
	enemy_spawns.append({"pos": ground(at.x, at.y, 0.1), "tower": false, "kind": kind,
		"route": route.map(func(p: Vector2) -> Vector3: return ground(p.x, p.y))})


func _bake() -> void:
	_bake_tank_map()
	super()


# --- Construções -----------------------------------------------------------

func _hedgehog(pos: Vector3) -> void:
	var b := Kit.body(self, pos, _rng.randf() * TAU)
	for rot: Vector3 in [Vector3(0.0, 0.0, 0.8), Vector3(0.8, 0.6, 0.0), Vector3(-0.7, 1.6, 0.5)]:
		Kit.box(b, Vector3(0.2, 2.6, 0.2), Vector3(0, 0.85, 0), METAL.darkened(0.2), rot)
	var s := BoxShape3D.new()
	s.size = Vector3(1.7, 1.6, 1.7)
	Kit.collider(b, s, Vector3(0, 0.8, 0))


func _wrecked_tank(pos: Vector3, yaw: float) -> void:
	var b := Kit.body(self, pos, yaw)
	var burnt := Armor.BURNT
	Kit.solid_box(b, Vector3(3.3, 1.2, 6.0), Vector3(0, 0.85, 0), burnt, Vector3(0.03, 0, 0.05))
	Kit.solid_box(b, Vector3(2.2, 0.8, 2.6), Vector3(0.2, 1.85, 0.3), burnt.lightened(0.06), Vector3(0.05, 0.5, 0.12))
	Kit.cylinder(b, 0.1, 0.12, 3.4, Vector3(-1.1, 1.7, -2.1), burnt, Vector3(-PI / 2.0 - 0.12, 0.5, 0), 7)
	for s: float in [-1.0, 1.0]:
		Kit.box(b, Vector3(0.6, 0.8, 5.6), Vector3(s * 1.45, 0.42, 0.1), burnt.lightened(0.03))


func _barn(pos: Vector3, yaw: float) -> void:
	var b := Kit.body(self, pos, yaw)
	Kit.solid_box(b, Vector3(7.0, 3.6, 10.0), Vector3(0, 1.8, 0), BRICK)
	var roof := PrismMesh.new()
	roof.size = Vector3(8.0, 2.4, 11.0)
	Kit.mesh(b, roof, Vector3(0, 4.8, 0), Kit.mat(Color(0.35, 0.3, 0.28)))
	Kit.collider(b, roof.create_convex_shape(), Vector3(0, 4.8, 0))
	Kit.box(b, Vector3(3.0, 2.8, 0.1), Vector3(0, 1.4, 5.02), WOOD)
	Kit.box(b, Vector3(3.0, 2.8, 0.1), Vector3(0, 1.4, -5.02), WOOD)


func _hay(pos: Vector3) -> void:
	var c := Crushable.make(self, pos, _rng.randf() * TAU, false)
	Kit.cylinder(c, 0.75, 0.75, 1.3, Vector3(0, 0.72, 0), Color(0.82, 0.68, 0.33), Vector3(0, 0, PI / 2.0), 10)
	var s := BoxShape3D.new()
	s.size = Vector3(1.3, 1.45, 1.4)
	Kit.collider(c, s, Vector3(0, 0.72, 0))


func _fence(pos: Vector3, yaw: float) -> void:
	var c := Crushable.make(self, pos, yaw, false)
	for x: float in [-2.2, 0.0, 2.2]:
		Kit.box(c, Vector3(0.16, 1.2, 0.16), Vector3(x, 0.5, 0), WOOD)
	for y: float in [0.45, 0.9]:
		Kit.box(c, Vector3(4.9, 0.14, 0.07), Vector3(0, y, 0.08), WOOD.lightened(0.1))
	var s := BoxShape3D.new()
	s.size = Vector3(4.9, 1.1, 0.2)
	Kit.collider(c, s, Vector3(0, 0.55, 0))


func _tree_at(p: Vector2) -> void:
	if absf(p.x) > 159.0 or absf(p.y) > 159.0 or not _is_free(p.x, p.y, 2.0):
		return
	var c := Crushable.make(self, ground(p.x, p.y, -0.1), _rng.randf() * TAU, true)
	var h := _rng.randf_range(0.8, 1.35)
	var trunk := Kit.cylinder(c, 0.16, 0.26, 2.6, Vector3(0, 1.3 * h, 0), WOOD.darkened(0.1), Vector3.ZERO, 6)
	trunk.scale = Vector3.ONE * h
	var leaf := Color(0.27, 0.42, 0.2).lerp(Color(0.45, 0.5, 0.2), _rng.randf() * 0.7)
	# Uma copa por árvore para que cada uma ainda possa tombar separadamente.
	if _rng.randf() < 0.45:
		var cones := Kit.colored_batch(Kit.cylinder_mesh(0.0, 1.0, 2.0, 7), 3)
		for i in 3:
			var radius := (1.7 - i * 0.4) * h
			var turn := Basis(Vector3.UP, i * 0.5).scaled_local(Vector3(radius, h, radius))
			cones.multimesh.set_instance_transform(i, Transform3D(turn, Vector3.UP * (2.6 + i * 1.15) * h))
			cones.multimesh.set_instance_color(i, leaf.darkened(0.15 - i * 0.05))
		c.add_child(cones)
	else:
		var balls := Kit.colored_batch(Kit.sphere_mesh(1.0, 1.7, 7, 4), 3)
		for i in 3:
			var at := Vector3((i - 1) * 0.7, 3.1 + i * 0.55, (i % 2) * 0.6 - 0.3) * h
			var r := (1.5 - i * 0.25) * h
			balls.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * r), at))
			balls.multimesh.set_instance_color(i, leaf.lightened(i * 0.05))
		c.add_child(balls)
	var s := CylinderShape3D.new()
	s.radius = 0.28 * h
	s.height = 3.0 * h
	Kit.collider(c, s, Vector3(0, 1.5 * h, 0))


## Só enfeite: não para balas nem tanques.
func _bush(pos: Vector3) -> void:
	var r := _rng.randf_range(0.4, 0.9)
	var tint := GRASS.darkened(_rng.randf_range(0.1, 0.35))
	Kit.mesh(self, Kit.sphere_mesh(1.0, 1.4, 6, 3), pos + Vector3.UP * r * 0.35, Kit.mat(tint)).scale = Vector3.ONE * r
