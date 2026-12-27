shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;

uniform bool rain;
varying float opacity;

void vertex() {
	vec3 velocity = rain ? vec3(3.5, -19.0, 0.0) : vec3(6.5, -0.25, 1.1);
	vec3 p = INSTANCE_CUSTOM.xyz * 22.0 + velocity * TIME * (0.8 + INSTANCE_CUSTOM.w * 0.4);
	// Cubo periódico no espaço do mundo, inclusive durante o voo.
	vec3 relative = mod(p - CAMERA_POSITION_WORLD + 11.0, 22.0) - 11.0;
	float d = length(relative);
	opacity = smoothstep(1.4, 3.0, d) * (1.0 - smoothstep(8.0, 11.0, d));
	vec3 along = normalize(velocity);
	vec3 side = normalize(cross(relative, along));
	vec2 size = rain ? vec2(0.013, 0.32) : vec2(0.021, 0.073);
	vec3 offset = side * VERTEX.x * size.x + along * VERTEX.y * size.y;
	VERTEX = mat3(VIEW_MATRIX) * (relative + offset);
}

void fragment() {
	ALBEDO = rain ? vec3(0.35, 0.52, 0.72) : vec3(0.72, 0.44, 0.2);
	ALPHA = opacity * (rain ? 0.115 : 0.095) * (1.0 - abs(UV.y - 0.5));
}
