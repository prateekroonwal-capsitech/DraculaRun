shader_type spatial;

// Packed-earth ground beside the road (no textures): two-scale world-space value noise
// mixes dirt, darker damp patches and a little dry grass, so it tiles with no seams.
// Mobile renderer; it fills much of a portrait screen, so it stays at 3 noise calls
// (12 hashes) per pixel: the third patch octave was cut (phones, 2026-12-22). The fine
// grain stays: without it the shaded street reads flat and computer-made.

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
	vec2 p = world_pos.xz;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));   // rotate octaves so their grids don't line up
	// Third octave (weight 0.15) replaced by its mean, so the patch mix keeps its balance.
	float big = noise(p / patch_size) * 0.55 + noise(rot * p / (patch_size * 0.4)) * 0.3 + 0.075;
	float grain = noise(rot * p / grain_size);
	vec3 c = mix(dark_color.rgb, dirt_color.rgb, smoothstep(0.25, 0.7, big));
	c = mix(c, grass_color.rgb, smoothstep(1.0 - grass_amount, 1.0, big) * 0.8);
	ALBEDO = c * (0.93 + 0.14 * grain);
	ROUGHNESS = 0.95;
}
