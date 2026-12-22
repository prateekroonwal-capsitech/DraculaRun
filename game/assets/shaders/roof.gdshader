shader_type spatial;

// Solid variant (no discard: keeps early depth rejection on mobile GPUs). The camera swaps a
// building to roof_fade.gdshader only while it fades. Code: roof_body.gdshaderinc.
#include "res://game/assets/shaders/roof_body.gdshaderinc"
