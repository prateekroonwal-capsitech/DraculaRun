// Body of plaster.gdshader (solid, the default) and plaster_fade.gdshader (OCCL_FADE: the camera's
// see-through dither). Edit the shader here.

// Painted plaster: flat brush steps, patches fallen off the bricks, an optional stone footing.
// 2 noise calls. The wash differs from house to house.
#include "res://game/assets/shaders/surface_common.gdshaderinc"

uniform vec4 plaster_color : source_color = vec4(0.7, 0.6, 0.62, 1.0);
uniform float patchiness : hint_range(0.0, 0.5) = 0.18;
uniform float plinth_height = 0.0;       // stone footing drawn along the ground (m)
uniform float bare_brick : hint_range(0.0, 1.0) = 0.5;   // how much plaster has fallen off
uniform float grime_height = 0.9;
uniform float grime_amount : hint_range(0.0, 1.0) = 0.6;

varying vec3 world_pos;
varying vec3 world_n;
varying flat float house;   // 0..1, one value per placed building

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	house = sc_hash(floor(MODEL_MATRIX[3].xz * 2.0 + 0.5));
}

void fragment() {
	sc_occlusion_fade(FRAGCOORD.xy, PROJECTION_MATRIX);
	vec2 uv = sc_face_uv(world_pos, world_n);
	// Each house its own wash: warm cream, rose, lilac.
	vec3 wash = house < 0.4 ? vec3(1.06, 1.0, 0.9) : (house < 0.72 ? vec3(1.06, 0.9, 0.92) : vec3(0.9, 0.9, 1.08));
	float big = sc_noise(uv * 0.55 + house * 40.0);
	float mid = sc_noise(uv * 2.6 + 3.1);
	float tone = big * 0.65 + mid * 0.35;
	vec3 c = plaster_color.rgb * wash;
	c *= 1.0 - patchiness * (step(0.52, tone) + step(0.68, tone)) * 0.75;                     // flat brush steps
	c *= 1.0 + patchiness * 0.5 * (1.0 - step(0.3, tone));
	// Fallen plaster (or the footing): bricks with ink joints, and an inked ragged edge.
	float hole = big + (mid - 0.5) * 0.34 - (1.0 - bare_brick * 0.36);
	float foot = plinth_height > 0.0 ? (plinth_height - uv.y) * 2.0 + (mid - 0.5) * 0.1 : -1.0;
	float open = max(hole, foot);
	if (open > -0.05 && abs(world_n.y) < 0.75) {
		vec2 b = uv / (foot > hole ? vec2(0.62, 0.3) : vec2(0.42, 0.2));
		b.x += mod(floor(b.y), 2.0) * 0.5;
		vec2 f = fract(b);
		float h = sc_hash(floor(b));
		vec3 brick = foot > hole ? mix(vec3(0.24, 0.19, 0.31), vec3(0.16, 0.12, 0.22), h) : mix(vec3(0.3, 0.13, 0.12), vec3(0.2, 0.09, 0.11), h);
		brick *= 1.0 + 0.45 * step(0.74, f.y) - 0.3 * step(0.86, f.x);
		vec3 ink = vec3(0.02, 0.012, 0.025);
		brick = mix(ink, brick, step(0.09, f.y) * step(0.05, f.x));
		float far = smoothstep(0.2, 0.5, length(fwidth(b)));
		brick = mix(brick, vec3(0.13, 0.08, 0.12), far);
		c = open > 0.0 ? brick : mix(c, ink, 0.75 * (1.0 - far));
	}
	ALBEDO = sc_grime(c, world_pos, grime_height, grime_amount);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
