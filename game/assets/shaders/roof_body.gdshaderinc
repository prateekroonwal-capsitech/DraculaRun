// Body of roof.gdshader (solid, the default) and roof_fade.gdshader (OCCL_FADE: the camera's
// see-through dither). Edit the shader here.

// Roofs: overlapping rows of slates or clay tiles (each row darker at its lower lip),
// or straw thatch. Rows follow world height, so any roof slope and ridge direction works.
#include "res://game/assets/shaders/surface_common.gdshaderinc"

uniform vec4 roof_color : source_color = vec4(0.17, 0.18, 0.2, 1.0);
uniform vec4 roof_color_alt : source_color = vec4(0.13, 0.14, 0.16, 1.0);
uniform float row_height = 0.16;
uniform float tile_width = 0.3;
uniform bool thatch = false;

varying vec3 world_pos;
varying vec3 world_n;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	sc_occlusion_fade(FRAGCOORD.xy, PROJECTION_MATRIX);
	vec2 hn = world_n.xz;
	float along = length(hn) > 0.05 ? dot(world_pos.xz, normalize(vec2(-hn.y, hn.x))) : world_pos.x;
	vec3 c;
	if (thatch) {
		float straw = sc_noise(vec2(along * 14.0, world_pos.y * 1.5));
		float clump = sc_noise(vec2(along * 1.5, world_pos.y * 2.5)) * 0.6 + sc_noise(vec2(along, world_pos.y) * 5.0) * 0.4;
		c = mix(roof_color_alt.rgb, roof_color.rgb, straw * 0.35 + clump * 0.65);
		c *= 0.85 + 0.15 * smoothstep(0.0, 0.25, fract(world_pos.y / (row_height * 2.0)));
	} else {
		float v = world_pos.y / row_height;
		float row = floor(v);
		float u = along / tile_width + mod(row, 2.0) * 0.5;
		float cell_h = sc_hash(vec2(floor(u), row));
		float fv = fract(v);
		float fu = fract(u);
		c = mix(roof_color.rgb, roof_color_alt.rgb, cell_h);
		c *= mix(0.55, 1.0, smoothstep(0.0, 0.3, fv));                 // shadow under the row above
		c *= mix(0.75, 1.0, smoothstep(0.0, 0.06, min(fu, 1.0 - fu)));  // gap between tiles
		c *= 0.9 + 0.2 * sc_noise(vec2(along, world_pos.y) * 9.0);       // moss and weathering
		float far = smoothstep(0.2, 0.5, length(fwidth(vec2(u, v))));
		c = mix(c, mix(roof_color.rgb, roof_color_alt.rgb, 0.5) * 0.85, far);
	}
	ALBEDO = c;
	ROUGHNESS = thatch ? 1.0 : 0.8;
}
