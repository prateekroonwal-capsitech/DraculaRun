shader_type spatial;
render_mode specular_disabled;

// See-through variant, used only while RunCameraController fades this building.
#define OCCL_FADE
#include "res://game/assets/shaders/window_painted_body.gdshaderinc"
