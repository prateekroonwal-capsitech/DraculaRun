shader_type spatial;

// Packed-earth ground beside the road (no textures): two-scale world-space value noise
// mixes dirt, darker damp patches and a little dry grass, so it tiles with no seams.
// Painted like the globe menu: flat steps, inked grass edges, pebbles. Mobile renderer; it fills
// much of a portrait screen, so it stays at 3 noise calls + 2 hashes per pixel.

uniform vec4 dirt_color : source_color = vec4(0.42, 0.36, 0.28, 1.0);
uniform vec4 dark_color : source_color = vec4(0.3, 0.26, 0.21, 1.0);
uniform vec4 grass_color : source_color = vec4(0.33, 0.36, 0.22, 1.0);
uniform float patch_size = 3.0;
uniform float grass_amount : hint_range(0.0, 1.0) = 0.35;
uniform float grain_size = 0.12;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {   // sin-free hash: stays smooth at mobile float precision
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = vec2(world_pos.x, -world_pos.z);
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));   // rotate octaves so their grids don't line up
	float mid = noise(rot * p / (patch_size * 0.3));
	float big = noise(p / patch_size) * 0.68 + mid * 0.32;
	float grain = noise(rot * p / grain_size * 0.55);
	float far = smoothstep(0.02, 0.09, length(fwidth(p)));
	// Flat brush steps: worn earth, damp earth, grass with an inked, ragged border.
	vec3 c = mix(dark_color.rgb, dirt_color.rgb, 0.35 + 0.65 * step(0.42, big + (grain - 0.5) * 0.12));
	c *= 1.0 + 0.1 * step(0.62, mid) - 0.1 * step(grain, 0.3) * (1.0 - far);
	float g = big + (grain - 0.5) * 0.2 - (1.0 - grass_amount * 0.95);
	vec3 grass = grass_color.rgb * (0.82 + 0.4 * step(0.55, grain) * (1.0 - far));
	c = mix(c, vec3(0.05, 0.035, 0.05), 0.6 * step(-0.018, g) * (1.0 - far));
	c = mix(c, grass, step(0.0, g));
	// Pebbles: some cells hold one, inked below and lit above.
	vec2 q = p / 0.62;
	vec2 id = floor(q);
	float h = hash(id + 3.0);
	vec2 o = fract(q) - 0.5 - (vec2(hash(id + 11.0), h) - 0.5) * 0.5;
	float rad = 0.07 + 0.11 * fract(h * 7.0);
	float d = length(o * vec2(1.0, 1.35)) - rad;
	float on = step(0.7, h) * (1.0 - far);
	c = mix(c, vec3(0.035, 0.022, 0.04), on * step(d, 0.035));
	c = mix(c, mix(dark_color.rgb, vec3(0.3, 0.26, 0.36), 0.7) * (o.y - o.x * 0.6 > rad * 0.1 ? 1.35 : 0.85), on * step(d, 0.0));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
