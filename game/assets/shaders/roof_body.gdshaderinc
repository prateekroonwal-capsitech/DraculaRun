// Body of roof.gdshader (solid, the default) and roof_fade.gdshader (OCCL_FADE: the camera's
// see-through dither). Edit the shader here.

// Painted roofs: rounded tiles with inked lips, or inked tiers of straw. Rows follow world height,
// so any roof slope and ridge direction works. One texture lookup.
#include "res://game/assets/shaders/surface_common.gdshaderinc"

uniform vec4 roof_color : source_color = vec4(0.5, 0.13, 0.15, 1.0);
uniform vec4 roof_color_alt : source_color = vec4(0.36, 0.08, 0.13, 1.0);
uniform float row_height = 0.24;
uniform float tile_width = 0.42;
uniform bool thatch = false;             // straw: `pattern` is thatch.png (4 tiers, 48 straws) instead of tiles.png (8 x 8)
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
uniform bool house_colors = false;      // crimson, slate or moss from house to house (as on the menu)

varying vec3 world_pos;
varying vec3 world_n;
varying float along;        // metres along the eaves
varying flat float house;   // 0..1, one value per placed building

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 hn = world_n.xz;
	along = length(hn) > 0.05 ? dot(world_pos.xz, normalize(vec2(-hn.y, hn.x))) : world_pos.x;
	house = sc_hash(floor(MODEL_MATRIX[3].xz * 2.0 + 0.5));
}

void fragment() {
	sc_occlusion_fade(FRAGCOORD.xy, PROJECTION_MATRIX);
	vec3 a = roof_color.rgb;
	vec3 b = roof_color_alt.rgb;
	if (house_colors && house > 0.45) {
		a = house < 0.75 ? vec3(0.085, 0.12, 0.26) : vec3(0.1, 0.17, 0.115);
		b = house < 0.75 ? vec3(0.05, 0.07, 0.18) : vec3(0.06, 0.11, 0.08);
	}
	vec2 span = thatch ? vec2(4.4, row_height * 4.0) : vec2(tile_width, row_height) * 8.0;
	vec3 t = texture(pattern, vec2(along, -world_pos.y) / span + house * 5.3).rgb;
	ALBEDO = mix(vec3(0.022, 0.012, 0.028), mix(a, b, t.r) * (0.4 + 1.2 * t.g), t.b);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
