class_name Fx
extends Node3D
## Efeitos visuais: traçantes, faíscas, marcas de tiro, explosões e fumaça.

const MAX_HOLES := 100
const MAX_CASINGS := 48
const MAX_DEBRIS := 40
const SCREEN_REACH := 17.0
const SCREEN_RADIUS := 4.2
const SCREEN_TIME := 9.0

static var root: Fx
static var _puff_material: StandardMaterial3D

var _holes: Array[Node3D] = []
var _casings: Array[Node3D] = []
var _debris: Array[Node3D] = []
var _scorches: Array[Node3D] = []
## Nuvens das cortinas de fumaça que ainda tapam a visão.
var _screens: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var _dust_mesh: QuadMesh


func _ready() -> void:
	root = self
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func tracer(from: Vector3, to: Vector3, color: Color, speed := 260.0, thick := 0.018, incoming := false) -> void:
	var dist := from.distance_to(to)
	var listener := get_tree().get_first_node_in_group("player") as Player if incoming else null
	if dist < 2.0:
		# Em espaço apertado a bala pode passar pelo ouvido sem traçante visível.
		if listener:
			listener.bullet_pass(from, to)
		return
	var length := minf(3.0 * speed / 260.0, dist * 0.5)
	var mi := Kit.mesh(self, Kit.box_mesh(Vector3.ONE), Vector3.ZERO, Kit.mat(color, 4.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dir := (to - from) / dist
	var up := Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP
	mi.look_at_from_position(from + dir * length * 0.5, to, up)
	mi.scale = Vector3(thick, thick, length)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", to - dir * length * 0.5, dist / speed)
	if listener:
		# O dano é instantâneo, mas o assobio acompanha a traçante até o ouvinte.
		var along := (listener.eyes() - from).dot(dir)
		if along > 0.0 and along < dist:
			var delay := maxf(0, along / speed - Sfx.FLYBY_PEAK)
			tw.parallel().tween_callback(listener.bullet_pass.bind(from, to)).set_delay(delay)
	tw.tween_callback(mi.queue_free)


## As peças só colidem com o cenário. Não bloqueiam tiros, pessoas ou veículos.
func _fragment(pos: Vector3, velocity: Vector3, size: Vector3, brass: bool) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = Game.LAYER_WORLD
	body.continuous_cd = brass
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.bounce = 0.42 if brass else 0.24
	body.physics_material_override.friction = 0.75
	body.linear_velocity = velocity
	body.angular_velocity = Vector3(11, _rng.randf_range(-19, 19), 8)
	body.position = pos
	body.rotation = Vector3(PI / 2, _rng.randf_range(-0.3, 0.3), 0)
	var shape := BoxShape3D.new()
	shape.size = size
	Kit.collider(body, shape, Vector3.ZERO)
	add_child(body)
	_retain(_casings if brass else _debris, body, MAX_CASINGS if brass else MAX_DEBRIS)
	var tw := body.create_tween()
	tw.tween_interval(5.0 if brass else 7.0)
	tw.tween_callback(body.queue_free)
	return body


## A superfície que recebeu a marca pode ter caído antes de chegar sua vez na fila.
func _retain(queue: Array[Node3D], item: Node3D, limit: int) -> void:
	queue.append(item)
	if queue.size() > limit:
		var oldest: Variant = queue.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()


func casing(pos: Vector3, velocity: Vector3, shell: bool) -> void:
	var r := 0.012 if shell else 0.007
	var length := 0.06 if shell else 0.04
	var body := _fragment(pos, velocity * _rng.randf_range(0.88, 1.12), Vector3(2 * r, length, 2 * r), true)
	var tube := Kit.cylinder(body, r, r, length, Vector3.ZERO, Color("ab3021") if shell else Gun.BRASS)
	var rim := Kit.cylinder(body, r * 1.1, r * 1.1, 0.009, Vector3.UP * length * 0.45, Gun.BRASS.darkened(0.18))
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func soldier_casing(muzzle: Marker3D, speed: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(muzzle.global_position) > 30.0 * 30.0:
		return
	var port := muzzle.position
	port.x += 0.05
	port.z = -0.42
	casing(muzzle.get_parent_node_3d().to_global(port), speed + muzzle.global_basis * Vector3(2, 1.4, 0.5), false)


func impact(pos: Vector3, normal: Vector3, color: Color, surface: Node3D = null) -> void:
	var p := CPUParticles3D.new()
	p.mesh = Kit.box_mesh(Vector3.ONE * 0.06)
	p.material_override = Kit.mat(color)
	p.amount = 9
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = normal
	p.spread = 40.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.5
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = pos
	p.emitting = true

	if not surface is StaticBody3D or not (surface.collision_layer & Game.LAYER_WORLD):
		return
	if pos.y < World.sea_level + 0.1 or normal.is_zero_approx():
		return
	# Borda lascada com miolo escuro, no plano da face atingida.
	var h := Node3D.new()
	surface.add_child(h)
	var up := Vector3.RIGHT if absf(normal.y) > 0.99 else Vector3.UP
	h.look_at_from_position(pos + normal * 0.003, pos + normal, up)
	h.rotate_object_local(Vector3.BACK, _rng.randf() * TAU)
	# O raio aleatório só muda a escala no plano da marca. As duas malhas
	# podem ser usadas de novo até em uma rajada com centenas de impactos.
	const R := 0.05
	var edge := Kit.cylinder(h, R, R, 0.003, Vector3.ZERO, color.lightened(0.24), Vector3(PI / 2, 0, 0), 7)
	var core := Kit.cylinder(h, R * 0.67, R * 0.61, 0.005, Vector3(0, 0, -0.003), Color("231d19"), Vector3(PI / 2, 0, 0), 8)
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var factor := _rng.randf_range(0.038, 0.058) / R
	h.scale = Vector3(factor * _rng.randf_range(0.78, 1.12), factor, 1.0)
	_retain(_holes, h, MAX_HOLES)


## `power` 1.0 equivale a uma granada.
func explosion(pos: Vector3, power := 1.0) -> void:
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.65, 0.3)
	glow.light_energy = 9.0
	glow.omni_range = 18.0 * power
	add_child(glow)
	glow.global_position = pos + Vector3(0, 0.8, 0)
	var fade := glow.create_tween()
	fade.tween_property(glow, "light_energy", 0.0, 0.45)
	fade.tween_callback(glow.queue_free)

	var ball := Kit.sphere_mesh(1.0, 2.0, 7, 4)
	for i in 7:
		var tint := Color(1.0, randf_range(0.4, 0.8), 0.2)
		var fire := Kit.mesh(self, ball, Vector3.ZERO, Kit.new_material(tint, 3.5))
		fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire.global_position = pos + Vector3(randf_range(-1, 1), randf_range(0.1, 1.5), randf_range(-1, 1)) * power
		fire.rotation = Vector3(randf(), randf(), randf()) * TAU
		fire.scale = Vector3.ONE * 0.2
		var tw := fire.create_tween()
		tw.tween_property(fire, "scale", Vector3.ONE * randf_range(0.8, 1.5) * power, 0.09)
		tw.tween_property(fire, "scale", Vector3.ONE * 0.01, randf_range(0.18, 0.34))
		tw.tween_callback(fire.queue_free)

	var smoke := puffs(Color(0.34, 0.29, 0.24), int(26 * power), 2.4)
	smoke.one_shot = true
	smoke.explosiveness = 0.95
	smoke.spread = 80.0
	smoke.initial_velocity_min = 1.0 * power
	smoke.initial_velocity_max = 4.5 * power
	smoke.damping_min = 1.5
	smoke.damping_max = 3.0
	smoke.scale_amount_min = 0.8 * power
	smoke.scale_amount_max = 1.7 * power
	smoke.finished.connect(smoke.queue_free)
	add_child(smoke)
	smoke.global_position = pos + Vector3(0, 0.4, 0)
	smoke.emitting = true

	var chips := CPUParticles3D.new()
	chips.mesh = Kit.box_mesh(Vector3.ONE * 0.14)
	chips.material_override = Kit.mat(World.dirt.darkened(0.35))
	chips.amount = int(28 * power)
	chips.lifetime = 1.3
	chips.one_shot = true
	chips.explosiveness = 1.0
	chips.direction = Vector3.UP
	chips.spread = 65.0
	chips.initial_velocity_min = 5.0
	chips.initial_velocity_max = 13.0 * power
	chips.gravity = Vector3(0, -16, 0)
	chips.scale_amount_min = 0.4
	chips.scale_amount_max = 1.3
	chips.finished.connect(chips.queue_free)
	add_child(chips)
	chips.global_position = pos + Vector3(0, 0.2, 0)
	chips.emitting = true
	_ground_burst(pos, power)


## A alvenaria também usa estes fragmentos, com a cor e a direção do trecho atingido.
func rubble(pos: Vector3, direction: Vector3, tint: Color, power: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(pos) > 110.0 * 110.0:
		return
	for i in 6:
		var a := (i + _rng.randf()) * TAU / 6
		var velocity := Vector3(cos(a), _rng.randf_range(0.65, 1.6), sin(a)) + direction
		var size := Vector3(0.31, 0.16, 0.22) * _rng.randf_range(0.55, 1.4) * power
		var body := _fragment(pos + velocity * 0.16, velocity * _rng.randf_range(3.0, 6.0) * power, size, false)
		Kit.box(body, Vector3.ONE, Vector3.ZERO, tint.darkened((i % 3) * 0.11)).scale = size


## Iscas: pontos brilhantes que caem devagar. Devolve o que os mísseis vão perseguir.
func flares(pos: Vector3, speed: Vector3) -> Node3D:
	var decoy := Node3D.new()
	add_child(decoy)
	decoy.global_position = pos
	for i in 8:
		var hot := Kit.box(decoy, Vector3.ONE * 0.28, Vector3.ZERO, Color.WHITE)
		hot.material_override = Kit.mat(Color(1.0, 0.85, 0.6), 7.0)
		hot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var trail := puffs(Color(0.85, 0.84, 0.8), 16, 0.9)
		trail.scale_amount_min = 0.25
		trail.scale_amount_max = 0.6
		hot.add_child(trail)
		trail.emitting = true
		var a := TAU * i / 8.0
		var out := Vector3(cos(a) * 9.0, randf_range(-3.0, 2.0), sin(a) * 9.0)
		var tw := hot.create_tween()
		tw.tween_property(hot, "position", out, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(hot, "position", out + Vector3(0, -9, 0), 2.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	var tw := decoy.create_tween()
	# Afasta-se de quem soltou, senão o míssil passaria por ele no caminho.
	var a := randf() * TAU
	tw.tween_property(decoy, "global_position", pos + speed * 0.4 + Vector3(cos(a) * 15.0, -9.0, sin(a) * 15.0), 1.3) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_interval(1.7)
	tw.tween_callback(decoy.queue_free)
	return decoy


## Cortina de fumaça: um arco de nuvens baixas na direção `yaw`, que tapa a visão por alguns segundos.
func smoke_screen(pos: Vector3, yaw: float) -> void:
	for i in 5:
		var out := Vector3.FORWARD.rotated(Vector3.UP, yaw + (i - 2) * 0.42) * SCREEN_REACH
		var cloud := puffs(Color(0.74, 0.75, 0.74), 90, 3.0)
		cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		cloud.emission_sphere_radius = 3.4
		# Já nasce encorpada, para a fumaça que se vê ser a que tapa a visão.
		cloud.preprocess = 1.3
		cloud.initial_velocity_max = 0.7
		cloud.gravity = Vector3(0.12, 0.25, 0.05)
		cloud.scale_amount_min = 1.8
		cloud.scale_amount_max = 3.1
		add_child(cloud)
		var at := pos + out + Vector3(0, 1.8, 0)
		cloud.global_position = at
		tracer(pos + Vector3(0, 2.2, 0), at, Color(0.9, 0.9, 0.85), 45.0, 0.12)
		var tw := cloud.create_tween()
		tw.tween_interval(0.35)
		tw.tween_callback(func() -> void: cloud.emitting = true)
		tw.tween_interval(0.5)
		tw.tween_callback(func() -> void: _screens.append(cloud))
		tw.tween_interval(SCREEN_TIME)
		tw.tween_callback(func() -> void:
			_screens.erase(cloud)
			cloud.emitting = false)
		tw.tween_interval(3.2)
		tw.tween_callback(cloud.queue_free)


## Se alguma cortina de fumaça fica entre os dois pontos.
func smoke_blocks(from: Vector3, to: Vector3) -> bool:
	for cloud in _screens:
		var at := cloud.global_position
		if Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) < SCREEN_RADIUS:
			return true
	return false


## Coluna de água de algo que caiu no mar.
func splash(pos: Vector3, size := 1.0) -> void:
	var p := puffs(Color(0.86, 0.93, 0.96), int(34 * size), 1.9)
	p.one_shot = true
	p.explosiveness = 0.9
	p.spread = 16.0
	p.gravity = Vector3(0, -13, 0)
	p.initial_velocity_min = 5.0 * size
	p.initial_velocity_max = 17.0 * size
	p.scale_amount_min = 1.0 * size
	p.scale_amount_max = 2.4 * size
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = pos
	p.emitting = true


## Bala antiaérea estourando no ar: um tufo escuro que some logo.
func flak_burst(pos: Vector3) -> void:
	var p := puffs(Color(0.2, 0.19, 0.18), 5, 0.9)
	p.one_shot = true
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_max = 1.6
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = pos
	p.emitting = true


## Clarão e poeira na boca de um canhão.
func muzzle_blast(pos: Vector3, dir: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 7.0
	light.omni_range = 14.0
	add_child(light)
	light.global_position = pos
	var ball := Kit.sphere_mesh(0.5, 1.0, 7, 4)
	for i in 3:
		var fire := Kit.mesh(light, ball, Vector3.ZERO, Kit.mat(Color(1.0, 0.7 - i * 0.12, 0.25), 4.0))
		fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire.global_position = pos + dir * i * 0.65
		fire.scale = Vector3.ONE * (1.0 - i * 0.25)
	var tw := light.create_tween()
	tw.tween_property(light, "scale", Vector3.ONE * 0.05, 0.1)
	tw.parallel().tween_property(light, "light_energy", 0.0, 0.1)
	tw.tween_callback(light.queue_free)

	var smoke := puffs(Color(0.72, 0.68, 0.6), 14, 1.1)
	smoke.one_shot = true
	smoke.explosiveness = 0.9
	smoke.direction = dir
	smoke.spread = 24.0
	smoke.initial_velocity_min = 2.0
	smoke.initial_velocity_max = 9.0
	smoke.damping_min = 6.0
	smoke.damping_max = 9.0
	smoke.scale_amount_min = 0.4
	smoke.scale_amount_max = 1.1
	smoke.finished.connect(smoke.queue_free)
	add_child(smoke)
	smoke.global_position = pos
	smoke.emitting = true


## Coluna de fumaça contínua: sinalização da zona de pouso ou destroços queimando.
func smoke_column(pos: Vector3, color: Color, size := 1.0, amount := 90) -> CPUParticles3D:
	var p := puffs(color, amount, 7.0)
	p.spread = 11.0
	p.initial_velocity_min = 2.2 * size
	p.initial_velocity_max = 3.6 * size
	p.gravity = Vector3(0.35, 0.05, 0.15)
	p.scale_amount_min = 1.3 * size
	p.scale_amount_max = 2.6 * size
	add_child(p)
	p.global_position = pos
	p.emitting = true
	return p


## Tufos opacos que crescem e encolhem até sumir (transparência pareceria bolha).
## Quem chama ajusta o movimento e adiciona à cena.
static func puffs(color: Color, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	if not _puff_material:
		_puff_material = StandardMaterial3D.new()
		_puff_material.vertex_color_use_as_albedo = true
		_puff_material.vertex_color_is_srgb = true
		_puff_material.roughness = 1.0
	p.mesh = Kit.sphere_mesh(0.5, 1.0, 7, 4)
	p.material_override = _puff_material
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3.UP
	p.gravity = Vector3(0.2, 0.5, 0.1)
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.2))
	grow.add_point(Vector2(0.45, 1.0))
	grow.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, color.darkened(0.12))
	ramp.set_color(1, color.lightened(0.25))
	p.color_ramp = ramp
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.emitting = false
	return p


## Só o contato com o chão levanta a onda. A base acompanha a inclinação local.
func _ground_burst(pos: Vector3, power: float) -> void:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.4, pos - Vector3.UP * (2.2 * power), Game.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.position.y <= World.sea_level or hit.normal.y < 0.55:
		return
	var n: Vector3 = hit.normal
	var side := n.cross(Vector3.RIGHT).normalized()
	var plane := Basis(side, n, side.cross(n))
	var radius := 1.7 * power
	var disc := Kit.cylinder(hit.collider, radius, radius, 0.025, Vector3.ZERO, Color(0.2, 0.15, 0.11), Vector3.ZERO, 11)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.global_transform = Transform3D(plane, hit.position)
	_retain(_scorches, disc, 28)
	rubble(hit.position + n * 0.15, Vector3.ZERO, World.dirt, power)

	var wave := puffs(World.dirt.lightened(0.17), 80, 1.15)
	wave.material_override = null
	wave.mesh = _dust_cloud()
	wave.color_ramp.set_color(1, Color(World.dirt.lightened(0.35), 0.0))
	wave.scale_amount_curve.clear_points()
	wave.scale_amount_curve.add_point(Vector2(0, 0.55))
	wave.scale_amount_curve.add_point(Vector2(0.45, 0.9))
	wave.scale_amount_curve.add_point(Vector2(1, 1))
	wave.local_coords = true
	wave.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	wave.emission_ring_axis = Vector3.UP
	wave.emission_ring_radius = 5.2
	wave.emission_ring_inner_radius = 4.4
	wave.emission_ring_height = 0.42
	wave.gravity = Vector3.UP * 1.2
	wave.one_shot = true
	wave.explosiveness = 1.0
	wave.scale_amount_min = 0.55
	wave.scale_amount_max = 1.5
	wave.finished.connect(wave.queue_free)
	add_child(wave)
	wave.global_transform = Transform3D(plane, hit.position + n * 0.14)
	wave.scale = Vector3(0.12, 0.35, 0.12) * power
	wave.emitting = true
	var tw := wave.create_tween()
	tw.tween_property(wave, "scale", Vector3(1.3, 0.84, 1.3) * power, 0.92).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Nuvens translúcidas com bordas suaves compartilham a mesma textura radial.
func _dust_cloud() -> QuadMesh:
	if not _dust_mesh:
		var falloff := GradientTexture2D.new()
		falloff.fill = GradientTexture2D.FILL_RADIAL
		falloff.fill_from = Vector2(0.5, 0.5)
		falloff.fill_to = Vector2(1.0, 0.5)
		falloff.gradient = Gradient.new()
		falloff.gradient.set_color(0, Color(1, 1, 1, 0.78))
		falloff.gradient.set_color(1, Color(1, 1, 1, 0))
		var m := StandardMaterial3D.new()
		m.albedo_texture = falloff
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 1.0
		_dust_mesh = QuadMesh.new()
		_dust_mesh.size = Vector2(2.25, 1.85)
		_dust_mesh.material = m
	return _dust_mesh


func flash(pos: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.light_energy = 3.0
	l.omni_range = 6.0
	add_child(l)
	l.global_position = pos
	var ball := Kit.sphere_mesh(0.09, 0.18, 6, 3)
	var mi := Kit.mesh(l, ball, Vector3.ZERO, Kit.mat(Color(1.0, 0.8, 0.4), 5.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := l.create_tween()
	tw.tween_interval(0.045)
	tw.tween_callback(l.queue_free)
