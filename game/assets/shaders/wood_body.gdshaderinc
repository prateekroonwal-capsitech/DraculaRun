// Body of wood.gdshader (solid, the default) and wood_fade.gdshader (OCCL_FADE: the camera's
// see-through dither). Edit the shader here.

// Weathered timber: grain runs along each beam's longest axis (object space),
// with darker knots and slow tone changes.
#include "res://game/assets/shaders/surface_common.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;   // painted/noise.png: soft / finer / grit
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
	// Painted planks: long brush strokes in flat steps with a few inked cracks.
	vec4 n = texture(noise_tex, vec2(grain_uv.x * 1.3, grain_uv.y * 22.0) / 16.0);
	float g = n.r;
	float tone = n.g;
	vec3 c = wood_color.rgb * (1.0 - grain_strength * 0.6 * step(0.5, g) + grain_strength * 0.7 * step(0.76, g));
	c *= 1.0 - 0.14 * step(0.55, tone);
	c = mix(c, vec3(0.02, 0.012, 0.02), 0.75 * (1.0 - smoothstep(0.1, 0.15, g)));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
