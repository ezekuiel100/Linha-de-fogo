extends RefCounted
## Condições noturnas por missão. A densidade acompanha a escala de combate do mapa.
const SAND := {"title": "Vento de areia", "fog": Color("8d7464"), "density": 0.012, "sight": 0.65, "dust": true}
const FOG := {"title": "Neblina", "fog": Color("708295"), "density": 0.006, "sight": 0.7}
const RAIN := {"title": "Chuva", "fog": Color("526e7e"), "density": 0.004, "sight": 0.72, "rain": true}
const STORM := {"title": "Chuva e neblina", "fog": Color("495e72"), "density": 0.013, "sight": 0.43, "rain": true}
const SEA := {"title": "Névoa marítima", "fog": Color("637ea3"), "density": 0.00058, "sight": 0.8}


static func apply(world: World, env: Environment, moon: DirectionalLight3D) -> void:
	var profile := world.weather
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://scripts/night_sky.gdshader")
	sky.set_shader_parameter("horizon", profile.fog)
	sky.set_shader_parameter("overcast", profile.has("rain"))
	env.sky.sky_material = sky
	env.ambient_light_color = Color("859dc9")
	env.ambient_light_energy = 0.24
	env.ambient_light_sky_contribution = 0.0
	env.fog_light_color = profile.fog
	env.fog_light_energy = 0.32
	env.fog_density = profile.density
	moon.rotation_degrees = Vector3(-20, 154, 0)
	moon.light_color = Color("a0c7ff")
	moon.light_energy = 0.38
	if profile.has("rain") or profile.has("dust"):
		_precipitation(world, profile.has("rain"))


## Um único lote de quadriláteros. O shader recicla as posições em torno da câmera.
static func _precipitation(world: World, rain: bool) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/weather.gdshader")
	mat.set_shader_parameter("rain", rain)
	var quad := QuadMesh.new()
	quad.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = quad
	batch.instance_count = 1800 if rain else 800
	var rng := RandomNumberGenerator.new()
	rng.seed = 901
	for i in batch.instance_count:
		batch.set_instance_transform(i, Transform3D.IDENTITY)
		batch.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var particles := MultiMeshInstance3D.new()
	particles.multimesh = batch
	particles.ignore_occlusion_culling = true
	particles.extra_cull_margin = world.view_distance
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(particles)


## Luz local sem mapa de sombras. As balizas usam só material emissivo.
static func light(parent: Node3D, pos: Vector3, color: Color, reach: float, power: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = pos
	lamp.light_color = color
	lamp.light_energy = power
	lamp.omni_range = reach
	parent.add_child(lamp)


static func beacon(parent: Node3D, pos: Vector3, color: Color) -> void:
	var bulb := Kit.box(parent, Vector3(0.32, 0.14, 0.35), pos, color)
	bulb.material_override = Kit.mat(color, 3.0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
