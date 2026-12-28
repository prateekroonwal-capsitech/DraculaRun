shader_type spatial;
render_mode specular_disabled, cull_disabled;

// Cut-off variant, used only while this building stands in front of Dracula (RunCameraController). Both sides are drawn:
// the inside of its walls shows above the cut.
#define OCCL_FADE
#include "res://game/assets/shaders/painted_surface_body.gdshaderinc"
