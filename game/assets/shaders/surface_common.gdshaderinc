// Shared helpers for the world-space building shaders (no textures).

float sc_hash(vec2 p) {   // sin-free hash: stays stable at mobile float precision
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float sc_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sc_hash(i), sc_hash(i + vec2(1.0, 0.0)), f.x),
			mix(sc_hash(i + vec2(0.0, 1.0)), sc_hash(i + vec2(1.0)), f.x), f.y);
}

// 2D coordinates on the face: (horizontal, up) on walls, (x, z) on tops.
vec2 sc_face_uv(vec3 wp, vec3 wn) {
	vec3 a = abs(wn);
	if (a.y > 0.75) return wp.xz;
	return vec2(a.x > a.z ? wp.z : wp.x, wp.y);
}

// Darker, browner near the ground with a ragged top edge.
vec3 sc_grime(vec3 c, vec3 wp, float height, float amount) {
	float edge = height * (0.75 + 0.5 * sc_noise(wp.xz * 1.7 + wp.y));
	float g = (1.0 - smoothstep(0.0, edge, wp.y)) * amount;
	return mix(c, c * vec3(0.62, 0.58, 0.52), g);
}
