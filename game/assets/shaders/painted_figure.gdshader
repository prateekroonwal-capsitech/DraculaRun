shader_type spatial;
render_mode specular_disabled;

// One plain colour of a painted figure (skin, hair, boots, belt, wood, metal).
#include "res://game/assets/shaders/painted_figure.gdshaderinc"

uniform vec4 color : source_color = vec4(0.5, 0.4, 0.35, 1.0);

void fragment() {
	ALBEDO = pf_paint(color.rgb, NORMAL, VIEW);
	ROUGHNESS = 1.0;
}
