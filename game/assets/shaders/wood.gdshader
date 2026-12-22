shader_type spatial;

// Solid variant (no discard: keeps early depth rejection on mobile GPUs). The camera swaps a
// building to wood_fade.gdshader only while it fades. Code: wood_body.gdshaderinc.
#include "res://game/assets/shaders/wood_body.gdshaderinc"
