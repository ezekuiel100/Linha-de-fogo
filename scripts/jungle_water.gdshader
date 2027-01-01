shader_type spatial;
render_mode cull_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform bool falling = false;
uniform vec3 deep : source_color = vec3(0.045, 0.32, 0.36);
uniform vec3 shallows : source_color = vec3(0.15, 0.67, 0.61);
uniform vec3 foam : source_color = vec3(0.78, 0.96, 0.91);
uniform vec4 rotor_a;
uniform vec4 rotor_b;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float downwash(vec4 rotor, float noise) {
	float height = rotor.y - world_pos.y;
	float radius = distance(rotor.xz, world_pos.xz);
	if (rotor.w <= 0.0 || height < 0.0 || height > 21.0 || radius > 15.0) {
		return 0.0;
	}
	float power = rotor.w * (1.0 - smoothstep(6.0, 21.0, height));
	float rings = sin(radius * 3.6 - TIME * 11.0 + noise * 0.9);
	float wake = smoothstep(1.8, 4.8, radius) * (1.0 - smoothstep(5.0, 15.0, radius));
	return power * wake * (0.26 + 0.62 * smoothstep(0.3, 1.0, rings));
}

void fragment() {
	if (falling) {
		// Os filetes mais claros se alongam ao cair e se desfazem na base.
		vec2 p = vec2(UV.x, UV.y - 8.0 * TIME);
		float ribbon = sin(p.x * 3.3 + 0.4 * sin(p.y * 0.5)) + sin(p.x * 8.0 + p.y * 0.35);
		float spray = sin(p.y * 1.4 + sin(p.x * 3.0)) * 0.45;
		float white = smoothstep(-1.1, 1.6, ribbon + spray) + 0.45 * smoothstep(15.0, 29.0, UV.y);
		ALBEDO = mix(shallows, foam, clamp(white + 0.22, 0.0, 1.0));
		ROUGHNESS = 0.68;
		ALPHA = 0.96;
	} else {
		// A profundidade até a margem inclui rochas, pilares e o casco da lancha.
		float depth = texture(scene_depth, SCREEN_UV).r;
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
		float gap = (VERTEX.z - behind.z / behind.w) * abs(dot(NORMAL, VIEW));
		// Na borda de uma copa o MSAA pode amostrar a árvore em vez do fundo.
		if (gap < 0.0) {
			gap = 1.5;
		}
		vec2 p = world_pos.xz - vec2(0.14, 0.8) * TIME;
		p.y += 0.45 * sin(0.29 * p.x + 0.4 * p.y) + 1.8 * cos(world_pos.x * 0.11 + world_pos.z * 0.1);
		float tide = sin(p.y * 1.6 + sin(p.x * 0.53)) + sin(0.78 * p.x + p.y * 3.1 + TIME);
		float ripple = tide + 0.55 * sin(p.x * 2.7 - p.y * 4.3 + sin(p.y * 3.1));
		vec3 water = mix(shallows, deep, smoothstep(0.0, 1.9, gap + 0.045 * tide));
		float edge = 1.0 - smoothstep(0.04, 0.17, gap + 0.06 * tide);
		float glint = smoothstep(1.99, 2.45, ripple) * (1.0 - smoothstep(65.0, 185.0, length(VERTEX)));
		float wash = max(downwash(rotor_a, ripple), downwash(rotor_b, ripple));
		ALBEDO = mix(water, foam, max(wash, max(edge * 0.7, glint * 0.43)));
		ROUGHNESS = 0.27;
		SPECULAR = 0.32;
		ALPHA = 0.87 + edge * 0.13;
	}
}
