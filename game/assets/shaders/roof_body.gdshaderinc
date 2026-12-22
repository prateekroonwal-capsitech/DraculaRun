// Body of roof.gdshader (solid, the default) and roof_fade.gdshader (OCCL_FADE: the camera's
// see-through dither). Edit the shader here.

// Painted roofs: rounded tiles with inked lips, or inked tiers of straw. Rows follow world height,
// so any roof slope and ridge direction works. 1-2 noise calls.
#include "res://game/assets/shaders/surface_common.gdshaderinc"

uniform vec4 roof_color : source_color = vec4(0.5, 0.13, 0.15, 1.0);
uniform vec4 roof_color_alt : source_color = vec4(0.36, 0.08, 0.13, 1.0);
uniform float row_height = 0.24;
uniform float tile_width = 0.42;
uniform bool thatch = false;
uniform bool house_colors = false;      // crimson, slate or moss from house to house (as on the menu)

varying vec3 world_pos;
varying vec3 world_n;
varying flat float house;   // 0..1, one value per placed building

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	house = sc_hash(floor(MODEL_MATRIX[3].xz * 2.0 + 0.5));
}

void fragment() {
	sc_occlusion_fade(FRAGCOORD.xy, PROJECTION_MATRIX);
	vec2 hn = world_n.xz;
	float along = length(hn) > 0.05 ? dot(world_pos.xz, normalize(vec2(-hn.y, hn.x))) : world_pos.x;
	float soft = sc_noise(vec2(along, world_pos.y) * 1.3 + house * 30.0);
	vec3 a = roof_color.rgb;
	vec3 b = roof_color_alt.rgb;
	if (house_colors && house > 0.45) {
		a = house < 0.75 ? vec3(0.085, 0.12, 0.26) : vec3(0.1, 0.17, 0.115);
		b = house < 0.75 ? vec3(0.05, 0.07, 0.18) : vec3(0.06, 0.11, 0.08);
	}
	float v = world_pos.y / row_height + (soft - 0.5) * 0.5;
	float row = floor(v);
	float fv = fract(v);
	float u = along / tile_width + mod(row, 2.0) * 0.5 + (sc_hash(vec2(row, 5.0)) - 0.5) * 0.3;
	float fu = fract(u);
	float h = sc_hash(vec2(floor(u), row));
	float far = smoothstep(0.22, 0.5, length(fwidth(vec2(u, v))));
	vec3 c;
	if (thatch) {
		float straw = sc_noise(vec2(along * 11.0, world_pos.y * 1.6));
		c = mix(b, a, step(0.34, straw) * 0.55 + step(0.62, straw) * 0.45);
		c *= 0.8 + 0.2 * step(0.45, soft);
		c *= mix(0.42, 1.0, smoothstep(0.03, 0.12, fv + (straw - 0.5) * 0.24));              // inked tiers
	} else {
		c = mix(a, b, floor(h * 4.0) / 3.0);
		c *= 1.0 - 0.18 * step(0.58, soft);
		// Rounded lower lip with an ink line; the lip catches the light, the top lies in shadow.
		float lip = 0.1 + 0.55 * pow(abs(fu - 0.5) * 2.0, 3.0) * 0.45;
		float ink = max(1.0 - smoothstep(lip, lip + 0.07, fv), 1.0 - smoothstep(0.03, 0.07, min(fu, 1.0 - fu)));
		c *= 1.0 + 0.5 * (1.0 - smoothstep(lip + 0.2, lip + 0.24, fv)) - 0.32 * step(0.8, fv);
		c = mix(c, vec3(0.022, 0.012, 0.028), ink * 0.92);
		c = mix(c, mix(a, b, 0.5) * 0.75, far);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
