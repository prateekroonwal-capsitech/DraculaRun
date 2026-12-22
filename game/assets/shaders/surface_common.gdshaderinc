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

// Camera occlusion fade (RunCameraController): a building between the camera and Dracula, or a
// tall one over the way ahead, gets occl_fade 0..1 and drops that share of its pixels in a 4x4
// ordered dither (screen-door see-through; stays in the cheap opaque pass on mobile). Only in the
// perspective camera view: the sun's orthographic shadow pass keeps the full shadow.
instance uniform float occl_fade : hint_range(0.0, 1.0) = 0.0;

// Only the *_fade shaders define OCCL_FADE: a shader that can discard loses early depth
// rejection on mobile GPUs, so solid buildings compile without it.
void sc_occlusion_fade(vec2 frag, mat4 proj) {
#ifdef OCCL_FADE
	if (occl_fade <= 0.0 || proj[3][3] != 0.0) {
		return;
	}
	float bayer[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
	ivec2 p = ivec2(mod(frag, 4.0));
	if ((bayer[p.x + p.y * 4] + 0.5) / 16.0 < occl_fade) {
		discard;
	}
#endif
}
