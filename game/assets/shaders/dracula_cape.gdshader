shader_type spatial;
render_mode specular_disabled;

// The Count's cape, painted like the globe menu: heavy folds from collar to hem in flat steps, inked
// creases, a crimson edge along the hem. Folds go by angle round his body (the mesh has no UVs), so
// they stay on the cloth as he turns. One noise call.
uniform vec4 color : source_color = vec4(0.25, 0.17, 0.36, 1.0);
uniform vec4 hem_color : source_color = vec4(0.62, 0.07, 0.13, 1.0);
uniform float folds = 11.0;
uniform float hem_height = 0.2;      // m above his feet
uniform float hem_width = 0.055;

varying vec3 local_pos;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float angle = atan(local_pos.x, -local_pos.z);
	float n = noise(vec2(angle * 3.0, local_pos.y * 2.6));
	float f = fract(angle * folds / TAU * 2.0 + (n - 0.5) * 0.7);
	float depth = smoothstep(1.55, 1.05, local_pos.y);                         // folds open below the shoulders
	vec3 c = color.rgb * (1.0 + 0.75 * step(0.12, f) * step(f, 0.34) * depth - 0.4 * step(0.66, f) * depth);
	c *= 1.0 - 0.16 * step(0.6, n);
	vec3 ink = vec3(0.012, 0.008, 0.018);
	c = mix(c, ink, 0.85 * depth * step(0.93, f + (n - 0.5) * 0.05));
	float hem = local_pos.y - hem_height - (n - 0.5) * 0.05;
	c = mix(c, hem_color.rgb * (0.8 + 0.5 * step(f, 0.45)), step(hem, 0.0));
	c = mix(c, ink, step(abs(hem), hem_width * 0.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
