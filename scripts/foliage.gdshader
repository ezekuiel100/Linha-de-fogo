shader_type spatial;
render_mode world_vertex_coords;

// Centro do rotor em coordenadas globais e potência atual.
uniform vec4 rotor_a;
uniform vec4 rotor_b;

vec3 downwash(vec4 rotor, vec3 p) {
	vec3 offset = p - rotor.xyz;
	float radius = length(offset.xz);
	if (rotor.w <= 0.0 || radius > 16.0 || offset.y < -24.0 || offset.y > 4.0) {
		return vec3(0.0);
	}
	float force = rotor.w * (1.0 - smoothstep(4.0, 16.0, radius));
	force *= 1.0 - smoothstep(6.0, 24.0, -offset.y);
	force *= 1.0 - smoothstep(0.0, 4.0, offset.y);
	float pulse = sin(TIME * 14.0 - radius * 1.8 + p.y);
	vec2 outwards = offset.xz / max(radius, 0.8);
	vec2 sweep = outwards + vec2(-outwards.y, outwards.x) * (0.28 + pulse * 0.19);
	return vec3(sweep.x, -0.66, sweep.y) * force * (0.86 + 0.14 * pulse);
}

void vertex() {
	float height = max(0.0, VERTEX.y - MODEL_MATRIX[3].y);
	float bend = smoothstep(0.0, 0.85, height) * (0.53 + 0.04 * min(height, 13.0));
	VERTEX += bend * (downwash(rotor_a, VERTEX) + downwash(rotor_b, VERTEX));
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
