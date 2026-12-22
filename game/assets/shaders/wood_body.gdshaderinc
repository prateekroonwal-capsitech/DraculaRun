// Body of wood.gdshader (solid, the default) and wood_fade.gdshader (OCCL_FADE: the camera's
// see-through dither). Edit the shader here.

// Weathered timber: grain runs along each beam's longest axis (object space),
// with darker knots and slow tone changes.
#include "res://game/assets/shaders/surface_common.gdshaderinc"

uniform vec4 wood_color : source_color = vec4(0.24, 0.16, 0.1, 1.0);
uniform float grain_strength : hint_range(0.0, 0.6) = 0.3;

varying vec2 grain_uv;   // x = along the beam, y = across it

void vertex() {
	vec3 a = abs(VERTEX);
	vec3 p = VERTEX;
	if (a.x >= a.y && a.x >= a.z) grain_uv = vec2(p.x, p.y + p.z);
	else if (a.y >= a.z) grain_uv = vec2(p.y, p.x + p.z);
	else grain_uv = vec2(p.z, p.x + p.y);
}

void fragment() {
	sc_occlusion_fade(FRAGCOORD.xy, PROJECTION_MATRIX);
	float g = sc_noise(vec2(grain_uv.x * 1.5, grain_uv.y * 40.0));
	float fine = sc_noise(vec2(grain_uv.x * 6.0, grain_uv.y * 120.0));
	float tone = sc_noise(grain_uv * 0.8 + 5.0);
	vec3 c = wood_color.rgb * (1.0 - grain_strength * 0.5 + grain_strength * g);
	c *= 0.9 + 0.1 * fine;
	c *= 0.85 + 0.3 * tone;
	ALBEDO = c;
	ROUGHNESS = 0.9;
}
