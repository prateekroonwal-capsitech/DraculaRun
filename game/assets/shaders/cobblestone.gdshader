shader_type spatial;
render_mode specular_disabled;

// Painted cobbles for every street, in world space so road tiles join seamlessly.
// The camera never yaws: left / far edges of a stone are its lit ones, as on the menu's road.
#include "res://game/assets/shaders/painted_stones.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(0.62, 0.5, 0.5, 1.0);
uniform vec4 stone_color_alt : source_color = vec4(0.47, 0.38, 0.45, 1.0);
uniform vec4 joint_color : source_color = vec4(0.17, 0.11, 0.17, 1.0);
uniform vec2 stone_size = vec2(0.82, 0.56);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = ps_stones(vec2(world_pos.x, -world_pos.z), stone_size, stone_color.rgb, stone_color_alt.rgb, joint_color.rgb);
	ROUGHNESS = 1.0;
}
