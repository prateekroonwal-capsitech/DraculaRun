shader_type spatial;

// Solid variant (no discard: keeps early depth rejection on mobile GPUs). The camera swaps a
// building to plaster_fade.gdshader only while it fades. Code: plaster_body.gdshaderinc.
#include "res://game/assets/shaders/plaster_body.gdshaderinc"
