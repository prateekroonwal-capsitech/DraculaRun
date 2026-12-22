shader_type spatial;
render_mode specular_disabled;

// Painted cobbles for every street (no textures), in world space so road tiles join seamlessly.
// The camera never yaws: left / far edges of a stone are its lit ones, as on the menu's road.
#include "res://game/assets/shaders/painted_stones.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(0.62, 0.5, 0.5, 1.0);
uniform vec4 stone_color_alt : source_color = vec4(0.47, 0.38, 0.45, 1.0);
uniform vec4 joint_color : source_color = vec4(0.17, 0.11, 0.17, 1.0);
uniform vec2 stone_size = vec2(0.82, 0.56);
uniform float joint_width : hint_range(0.0, 0.2) = 0.035;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float far;
	ALBEDO = ps_stones(vec2(world_pos.x, -world_pos.z), stone_size, joint_width, 0.22, 0.42,
			stone_color.rgb, stone_color_alt.rgb, joint_color.rgb, far);
	ROUGHNESS = 1.0;
}
