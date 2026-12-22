// Body of plaster.gdshader (solid, the default) and plaster_fade.gdshader (OCCL_FADE: the camera's
// see-through dither). Edit the shader here.

// Lime plaster / whitewash: uneven tone, rain streaks running down, grime at the base.
#include "res://game/assets/shaders/surface_common.gdshaderinc"

uniform vec4 plaster_color : source_color = vec4(0.52, 0.46, 0.4, 1.0);
uniform float patchiness : hint_range(0.0, 0.5) = 0.18;
uniform float streaks : hint_range(0.0, 0.5) = 0.15;
uniform float grime_height = 0.9;
uniform float grime_amount : hint_range(0.0, 1.0) = 0.8;

varying vec3 world_pos;
varying vec3 world_n;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	sc_occlusion_fade(FRAGCOORD.xy, PROJECTION_MATRIX);
	vec2 uv = sc_face_uv(world_pos, world_n);
	float big = sc_noise(uv * 0.6) * 0.6 + sc_noise(uv * 1.7 + 3.1) * 0.4;
	float grain = sc_noise(uv * 9.0) * 0.5 + sc_noise(uv * 23.0) * 0.5;
	float streak = sc_noise(vec2(uv.x * 1.8, uv.y * 0.25)) * sc_noise(vec2(uv.x * 0.7 + 9.0, 1.0));   // a few soft runs
	vec3 c = plaster_color.rgb * (1.0 - patchiness + 2.0 * patchiness * big);
	c *= 1.0 - streaks * smoothstep(0.3, 0.7, streak);
	c *= 0.95 + 0.1 * grain;
	ALBEDO = sc_grime(c, world_pos, grime_height, grime_amount);
	ROUGHNESS = 0.95;
}
