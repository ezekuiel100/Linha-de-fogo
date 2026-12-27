shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	vec3 rgb = texture(scene, SCREEN_UV).rgb;
	float luma = dot(rgb, vec3(0.24, 0.62, 0.14));
	// Amplifica as sombras e comprime os clarões de disparos e explosões.
	float gain = 1.0 - exp(-3.6 * max(0.0, luma - 0.025));
	vec2 p = SCREEN_UV * 2.0 - 1.0;
	float edge = 1.0 - 0.23 * smoothstep(0.45, 1.65, dot(p, p));
	vec3 phosphor = mix(vec3(0.34, 1.0, 0.59), vec3(0.84, 1.0, 0.88), gain * gain);
	// Preserva o ponto de mira e o laser vermelho do atirador.
	float laser = smoothstep(0.42, 0.68, rgb.r - max(rgb.g, rgb.b));
	vec3 night = (vec3(0.01, 0.045, 0.027) + gain * phosphor) * edge;
	COLOR = vec4(mix(night, rgb, laser), 1.0);
}
