// Body of masonry.gdshader (solid, the default) and masonry_fade.gdshader (OCCL_FADE: the camera's
// see-through dither). Edit the shader here.

// Cut-stone walls: staggered blocks with mortar joints, a tone per block,
// surface grain and grime near the ground. World space, so walls tile seamlessly.
#include "res://game/assets/shaders/surface_common.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(0.36, 0.33, 0.31, 1.0);
uniform vec4 stone_color_alt : source_color = vec4(0.29, 0.27, 0.26, 1.0);
uniform vec4 mortar_color : source_color = vec4(0.2, 0.19, 0.18, 1.0);
uniform vec2 block_size = vec2(0.7, 0.35);
uniform float mortar_width : hint_range(0.0, 0.2) = 0.05;
uniform float grime_height = 1.2;
uniform float grime_amount : hint_range(0.0, 1.0) = 0.7;

varying vec3 world_pos;
varying vec3 world_n;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	sc_occlusion_fade(FRAGCOORD.xy, PROJECTION_MATRIX);
	vec2 uv = sc_face_uv(world_pos, world_n) / block_size;
	float row = floor(uv.y);
	uv.x += mod(row, 2.0) * 0.5 + sc_hash(vec2(row, 7.0)) * 0.3;
	vec2 cell = floor(uv);
	vec2 f = fract(uv);
	float h = sc_hash(cell);
	// distance to the nearest joint, in block-size units scaled to metres
	vec2 e = min(f, 1.0 - f) * block_size;
	float joint = min(e.x, e.y);
	float m = smoothstep(mortar_width * 0.5, mortar_width * 0.5 + 0.02, joint);
	vec3 stone = mix(stone_color.rgb, stone_color_alt.rgb, h);
	stone *= 0.85 + 0.3 * sc_noise(uv * vec2(6.0, 12.0) + h * 10.0);   // weathering
	stone *= mix(0.82, 1.0, smoothstep(0.0, 0.06, joint - mortar_width * 0.5));  // worn edges
	vec3 c = mix(mortar_color.rgb, stone, m);
	// fade the pattern where a block is only a few pixels, so it doesn't shimmer
	float far = smoothstep(0.15, 0.4, length(fwidth(uv)));
	c = mix(c, mix(mortar_color.rgb, mix(stone_color.rgb, stone_color_alt.rgb, 0.5), 0.85), far);
	ALBEDO = sc_grime(c, world_pos, grime_height, grime_amount);
	ROUGHNESS = mix(1.0, 0.88, m);
}
