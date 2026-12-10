shader_type spatial;
// Bat particle: a camera-facing silhouette (sprites/single/vfx/bat.svg) whose wings flap.
// Needs a QuadMesh with subdivide_width >= 1, so the body stays put while the tips move.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D silhouette : filter_linear_mipmap, repeat_disable;
uniform float flaps_per_second = 7.0;
uniform float flap_height = 0.45;

void vertex() {
	float tip = abs(UV.x - 0.5) * 2.0;
	float flap = sin((TIME * flaps_per_second + float(INSTANCE_ID) * 0.37) * TAU);
	VERTEX.y += tip * flap * flap_height * 0.4;
	VERTEX.x *= 1.0 - 0.2 * abs(flap);
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = texture(silhouette, UV).a * COLOR.a;
}
