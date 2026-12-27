shader_type sky;

uniform vec3 horizon : source_color;
uniform bool overcast;

void sky() {
	vec3 dir = EYEDIR;
	float h = max(dir.y, 0.0);
	vec3 zenith = vec3(0.002, 0.005, 0.017);
	vec3 sky_color = mix(zenith, horizon * 0.32, exp(-h * 5.5));
	// Pequenos pontos fixos no céu, atenuados pela névoa do horizonte.
	vec2 cell = dir.xz / (1.0 + h) * 240.0;
	vec2 tile = floor(cell);
	float seed = fract(sin(dot(tile, vec2(13.17, 79.41))) * 4375.3);
	float star = 1.0 - smoothstep(0.015, 0.145, length(fract(cell) - 0.5));
	sky_color += star * step(0.977, seed) * smoothstep(0.06, 0.5, h) * 0.5;

	float radius = distance(dir, normalize(vec3(0.46, 0.38, -0.94)));
	vec3 moon = vec3(0.65, 0.8, 1.0);
	sky_color += moon * (0.16 * exp(-radius * 12.0) + 1.65 * (1.0 - smoothstep(0.029, 0.031, radius)));
	// Nuvens baixas na selva. O céu é estático para reaproveitar o mapa de reflexos.
	if (overcast) {
		vec2 uv = dir.xz / (h + 0.25);
		float cover = sin(uv.y * 8.0 + sin(uv.x * 6.0)) + 0.5 * cos(uv.x * 11.0 + uv.y * 15.0);
		float layer = floor(cover * 3.0) / 9.0;
		sky_color = mix(sky_color, horizon * (0.16 + layer * 0.08), 0.88 + layer * 0.2);
	}
	COLOR = sky_color;
}
