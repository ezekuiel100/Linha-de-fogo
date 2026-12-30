shader_type canvas_item;
render_mode unshaded;

uniform float pressure;
uniform vec2 direction;

void fragment() {
	// A periferia fecha sob fogo contínuo. O centro e o retículo ficam limpos.
	vec2 p = UV * 2.0 - 1.0;
	float edge = smoothstep(0.32, 1.32, length(p));
	float side = smoothstep(0.15, 1.05, dot(p, direction));
	float pulse = side * smoothstep(0.55, 1.0, length(p));
	vec3 shade = mix(vec3(0.025, 0.04, 0.065), vec3(0.52, 0.66, 0.74), pulse * 0.62);
	COLOR = vec4(shade, edge * (0.62 * pressure + 0.2 * pulse));
}
