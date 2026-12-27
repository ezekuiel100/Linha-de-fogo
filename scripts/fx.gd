class_name Fx
extends Node3D
## Efeitos visuais: traçantes, faíscas, marcas de tiro, explosões e fumaça.

const MAX_HOLES := 80

static var root: Fx

var _holes: Array[Node3D] = []


func _ready() -> void:
	root = self
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func tracer(from: Vector3, to: Vector3, color: Color, speed := 260.0, thick := 0.018) -> void:
	var dist := from.distance_to(to)
	if dist < 2.0:
		return
	var m := BoxMesh.new()
	var length := minf(3.0 * speed / 260.0, dist * 0.5)
	m.size = Vector3(thick, thick, length)
	var mi := Kit.mesh(self, m, Vector3.ZERO, Kit.mat(color, 4.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dir := (to - from) / dist
	var up := Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP
	mi.look_at_from_position(from + dir * length * 0.5, to, up)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", to - dir * length * 0.5, dist / speed)
	tw.tween_callback(mi.queue_free)


## Ejeção puramente visual. A cápsula segue em queda livre mesmo se a câmera virar.
func casing(pos: Vector3, velocity: Vector3, shell: bool) -> void:
	var r := 0.011 if shell else 0.006
	var length := 0.06 if shell else 0.036
	var body := Kit.cylinder(self, r, r, length, pos, Color("ab3021") if shell else Gun.BRASS)
	var rim := Kit.cylinder(body, r * 1.1, r * 1.1, 0.009, Vector3.UP * length * 0.45, Gun.BRASS.darkened(0.18))
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := body.create_tween()
	tw.tween_method(func(t: float) -> void:
		body.global_position = pos + velocity * t + Vector3.DOWN * 4.9 * t * t
		body.rotation = Vector3(1.57 + t * 13.0, t * 21.0, 0.0), 0.0, 0.45, 0.45)
	tw.tween_callback(body.queue_free)


func impact(pos: Vector3, normal: Vector3, color: Color, hole := true) -> void:
	var p := CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.06
	m.material = Kit.mat(color)
	p.mesh = m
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

	if not hole or pos.y < World.sea_level + 0.6:
		return
	var h := Kit.box(self, Vector3(0.07, 0.07, 0.01), Vector3.ZERO, Color(0.08, 0.07, 0.06))
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up := Vector3.RIGHT if absf(normal.y) > 0.99 else Vector3.UP
	h.look_at_from_position(pos, pos + normal, up)
	_holes.append(h)
	if _holes.size() > MAX_HOLES:
		_holes.pop_front().queue_free()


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

	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 7
	ball.rings = 4
	for i in 7:
		var tint := Color(1.0, randf_range(0.4, 0.8), 0.2)
		var fire := Kit.mesh(self, ball, Vector3.ZERO, Kit.mat(tint, 3.5))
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
	var chip := BoxMesh.new()
	chip.size = Vector3.ONE * 0.14
	chip.material = Kit.mat(World.dirt.darkened(0.35))
	chips.mesh = chip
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
	_scorch(pos, 1.7 * power)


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
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 7
	ball.rings = 4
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
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 7
	ball.rings = 4
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	ball.material = m
	p.mesh = ball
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


## Mancha escura no chão, inclinada conforme o terreno.
func _scorch(pos: Vector3, radius: float) -> void:
	if pos.y < World.sea_level + 2.0:
		return
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.6, 0), pos - Vector3(0, 1.5, 0), Game.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var n: Vector3 = hit.normal
	var side := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP).normalized()
	var disc := Kit.cylinder(self, radius, radius, 0.03, Vector3.ZERO, Color(0.2, 0.15, 0.11), Vector3.ZERO, 9)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.global_transform = Transform3D(Basis(side, n, side.cross(n)).orthonormalized(), hit.position)


func flash(pos: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.light_energy = 3.0
	l.omni_range = 6.0
	add_child(l)
	l.global_position = pos
	var ball := SphereMesh.new()
	ball.radius = 0.09
	ball.height = 0.18
	ball.radial_segments = 6
	ball.rings = 3
	var mi := Kit.mesh(l, ball, Vector3.ZERO, Kit.mat(Color(1.0, 0.8, 0.4), 5.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := l.create_tween()
	tw.tween_interval(0.045)
	tw.tween_callback(l.queue_free)
