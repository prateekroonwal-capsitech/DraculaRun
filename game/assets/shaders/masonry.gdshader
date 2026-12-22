shader_type spatial;

// Solid variant (no discard: keeps early depth rejection on mobile GPUs). The camera swaps a
// building to masonry_fade.gdshader only while it fades. Code: masonry_body.gdshaderinc.
#include "res://game/assets/shaders/masonry_body.gdshaderinc"
