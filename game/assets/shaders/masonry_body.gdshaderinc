// Body of masonry.gdshader (solid, the default) and masonry_fade.gdshader (OCCL_FADE: the camera's
// see-through dither). Edit the shader here.

// Painted cut-stone walls: uneven blocks, ink joints, lit top edges. World space, so walls tile.
#include "res://game/assets/shaders/surface_common.gdshaderinc"
#include "res://game/assets/shaders/painted_stones.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(0.5, 0.45, 0.58, 1.0);
uniform vec4 stone_color_alt : source_color = vec4(0.39, 0.35, 0.48, 1.0);
uniform vec4 mortar_color : source_color = vec4(0.16, 0.12, 0.2, 1.0);
uniform vec2 block_size = vec2(0.7, 0.35);
uniform float mortar_width : hint_range(0.0, 0.2) = 0.05;
uniform float grime_height = 1.2;
uniform float grime_amount : hint_range(0.0, 1.0) = 0.5;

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
	float far;
	vec3 c = ps_stones(sc_face_uv(world_pos, world_n), block_size, mortar_width * 0.45, 0.1, 0.4,
			stone_color.rgb, stone_color_alt.rgb, mortar_color.rgb, far);
	ALBEDO = sc_grime(c, world_pos, grime_height, grime_amount);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
