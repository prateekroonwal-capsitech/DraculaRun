shader_type spatial;
render_mode specular_disabled;

// Solid variant (no discard: keeps early depth rejection on mobile GPUs). The camera swaps a
// building to painted_surface_fade.gdshader only while it fades.
#include "res://game/assets/shaders/painted_surface_body.gdshaderinc"
