extends Node3D
## Rio da Selva. As margens, o lago e os encontros da ponte fazem parte do relevo
## que o piloto automático, a lancha e a navegação consultam.

const Night := preload("res://scripts/night.gd")
const WATER := -5.0
const FALLS := Vector2(52, -4)
const CREST := 18.0
const BRIDGE := Vector2(-65, -92)
const DECK := 4.5
const STEEL := Color("ad4228")
const PIER := Color("776f5e")
const FOAM := Color("c1f4ed")

var water := ShaderMaterial.new()


static func carve(p: Vector2, bank: float, hills: float) -> float:
	var h := lerpf(WATER - 1.2, hills, smoothstep(10.0, 46.0, bank))
	var b := (p - BRIDGE).abs()
	if b.y < 18.0 and b.x < 52.0:
		var approach := smoothstep(15.0, 27.0, b.x) * (1.0 - smoothstep(35.0, 52.0, b.x))
		h = lerpf(h, DECK, approach * (1.0 - smoothstep(5.0, 18.0, b.y)))
	var f := p - FALLS
	if absf(f.x) < 58.0 and f.y > -51.0 and f.y < 65.0:
		# Poço aberto a oeste para o canal. Atrás da queda, o rio nasce entre as pedras.
		var pool := (f - Vector2(-5, 18)) * Vector2(0.87, 1.0)
		h = lerpf(WATER - 1.4, h, smoothstep(25.0, 46.0, pool.length()))
		var shelf := maxf(absf(f.x) - 16.0, -f.y - 29.0)
		var rim := maxf(absf(f.x) - 10.0, -f.y - 20.0)
		var top := CREST - 1.2 + 5.0 * smoothstep(0.0, 7.0, rim)
		var weight := (1.0 - smoothstep(1.0, 21.0, shelf)) * (1.0 - smoothstep(-7.0, 2.0, f.y))
		h = lerpf(h, top, weight)
	return h


static func on_road(p: Vector2) -> bool:
	var b := (p - BRIDGE).abs()
	return b.x > 24.0 and b.x < 48.0 and b.y < 3.6


static func clear_bank(p: Vector2) -> bool:
	var b := (p - BRIDGE).abs()
	var f := p - FALLS
	return (b.x < 49.0 and b.y < 9.0) or (absf(f.x) < 21.0 and f.y > -29.0 and f.y < 7.0)


func build(half: float, night: bool) -> void:
	water.shader = preload("res://scripts/jungle_water.gdshader")
	var plane := PlaneMesh.new()
	# Continua sob as serras ao fundo, além da parte navegável.
	plane.size = Vector2.ONE * half * 3.2
	Kit.mesh(self, plane, Vector3.UP * WATER, water).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_waterfall()
	_bridge(night)


func _waterfall() -> void:
	var bank := Kit.body(self, Vector3(FALLS.x, 0, FALLS.y))
	var rng := RandomNumberGenerator.new()
	rng.seed = 76
	# Colunas de basalto de alturas diferentes deixam duas bocas para a água.
	for i in range(-5, 6):
		var x := i * 4.5
		var side := absi(i) >= 3
		var h := rng.randf_range(19.0, 24.0) if side else CREST - 1.1
		var face := rng.randf_range(-0.8, 3.0) if side else -2.9
		_column(bank, rng, x, face, h, 3.6, side)
		if side:
			_column(bank, rng, x, face + 4.1, h - rng.randf_range(6.0, 15.0), 3.1, true)
	_column(bank, rng, 2, 0.5, CREST + 1.5, 2.8, true)
	var pool := PlaneMesh.new()
	pool.size = Vector2(30, 26)
	Kit.mesh(bank, pool, Vector3(0, CREST, -13), water).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cascade(bank, -5.3, 10.5)
	_cascade(bank, 7.6, 7.1)
	for i in 32:
		var side := 1.0 if i % 2 else -1.0
		var p := Vector3(side * rng.randf_range(12, 24), WATER, rng.randf_range(6, 16))
		if i < 12:
			p = Vector3(side * rng.randf_range(8, 14), CREST - 0.4, rng.randf_range(-22, -4))
		var r := rng.randf_range(0.8, 4.4)
		Kit.rock(self, bank.position + p, Vector3(r, r * 0.77, r), Color("394949"), rng)


func _column(bank: StaticBody3D, rng: RandomNumberGenerator, x: float, z: float, top: float, radius: float, moss: bool) -> void:
	var h := top - WATER + 1.5
	var center := Vector3(x, top - h * 0.5, z)
	var stone := Color("364448").lerp(Color("65716b"), 0.5 + 0.5 * sin(x + z))
	var rings: Array[PackedVector3Array] = []
	for level: Vector2 in [Vector2(-0.5, 1.32), Vector2(0.17, 1.08), Vector2(0.45, 1.0), Vector2(0.5, 0.79)]:
		var ring := PackedVector3Array()
		for i in 7:
			var d := Vector2.from_angle(TAU * i / 7.0 + x) * radius * level.y * rng.randf_range(0.8, 1.13)
			ring.append(Vector3(d.x, h * level.x + rng.randf_range(-0.55, 0.4), d.y))
		rings.append(ring)
	var col := Kit.loft(bank, rings, center, stone)
	Kit.collider(bank, col.mesh.create_convex_shape(), center)
	if moss:
		var crown := Kit.colored_batch(Kit.sphere_mesh(1.0, 1.4, 7, 3), 6)
		crown.position = center
		for i in 6:
			var pos := rings[-1][i] * Vector3(0.8, 1, 0.8)
			var green := Color("38591c").lerp(Color("65862b"), rng.randf())
			var size := Vector3(radius * 0.64, rng.randf_range(0.7, 2.1), radius * 0.55)
			crown.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(size), pos))
			crown.multimesh.set_instance_color(i, green)
			if pos.z > 0:
				var drop := rng.randf_range(1.0, 5.5)
				var at := center + pos + Vector3(0, -drop * 0.44, 1.2)
				var vine := Kit.cylinder(bank, 0.22, 0.06, drop, at, Color("446221"), Vector3.ZERO, 5)
				vine.visibility_range_end = 130
		bank.add_child(crown)


## Perfil da lâmina de água em (avanço, queda). A textura corre pela curva inteira.
func _cascade(bank: StaticBody3D, x: float, width: float) -> void:
	var profile := [Vector2(-2, 0), Vector2(0, 0), Vector2(1.8, 0.5), Vector2(3.2, 2.5),
		Vector2(4.6, 7), Vector2(5.8, 14), Vector2(7, CREST - WATER + 0.6)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size():
		var p: Vector2 = profile[i]
		for s in 2:
			var u := (s - 0.5) * width
			st.set_uv(Vector2(x + u, p.x + p.y))
			st.add_vertex(Vector3(x + u * (1.0 + p.y * 0.006), CREST - p.y, p.x))
		if i > 0:
			for j: int in [0, 1, 2, 2, 1, 3]:
				st.add_index((i - 1) * 2 + j)
	st.generate_normals()
	var sheet := ShaderMaterial.new()
	sheet.shader = preload("res://scripts/jungle_water.gdshader")
	sheet.set_shader_parameter("falling", true)
	Kit.mesh(bank, st.commit(), Vector3.ZERO, sheet).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spray := Fx.puffs(FOAM, 48, 1.6)
	spray.position = Vector3(x, WATER, 7.3)
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(width * 0.55, 0.2, 1.0)
	spray.initial_velocity_min = 1.3
	spray.initial_velocity_max = 3.0
	spray.gravity = Vector3(0, -2, 2.5)
	spray.scale_amount_min = 0.7
	spray.scale_amount_max = 2.2
	spray.preprocess = 1.6
	bank.add_child(spray)
	spray.emitting = true


## Treliças nas laterais. O vão central fica livre até o tabuleiro para a lancha.
func _bridge(night: bool) -> void:
	var b := Kit.body(self, Vector3(BRIDGE.x, DECK, BRIDGE.y))
	Kit.solid_box(b, Vector3(60, 0.8, 7.6), Vector3(0, -0.35, 0), Color("424346"))
	for i in 12:
		Kit.box(b, Vector3(2.7, 0.02, 0.18), Vector3(i * 5 - 27.5, 0.06, 0), Color("ffcb67"))
	for s: float in [-1.0, 1.0]:
		Kit.solid_box(b, Vector3(2.5, 11, 7), Vector3(s * 20, -6, 0), PIER)
		var z := 3.55 * s
		Kit.solid_box(b, Vector3(60, 0.6, 0.5), Vector3(0, 0.25, z), STEEL)
		Kit.solid_box(b, Vector3(50, 0.46, 0.46), Vector3(0, 4.5, z), STEEL)
		for i in 12:
			var x := i * 5 - 27.5
			var tilt := 0.71 if i % 2 == 0 else -0.71
			Kit.solid_box(b, Vector3(6.7, 0.32, 0.38), Vector3(x, 2.35, z), STEEL, Vector3(0, 0, tilt))
			if i % 2 == 0:
				Kit.box(b, Vector3(0.3, 4.4, 0.3), Vector3(x + 2.5, 2.2, z), STEEL.darkened(0.2))
		for x: float in [-25, 25]:
			var lamp := Vector3(x, 4.85, z)
			Night.beacon(b, lamp, Color("ff4925"))
			if night:
				Night.light(b, lamp, Color("ff6426"), 7.0, 3.0)
