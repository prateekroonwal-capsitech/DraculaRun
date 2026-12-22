// Body of window_painted.gdshader (solid) and window_painted_fade.gdshader (OCCL_FADE). Edit here.

// Painted window on a box: inked frame, glazing bars and uneven old panes. BoxMesh UVs give each
// face a third by a half of the sheet, so the picture lands on every face. No texture, no noise.
#include "res://game/assets/shaders/surface_common.gdshaderinc"

uniform vec4 glass_color : source_color = vec4(0.16, 0.13, 0.27, 1.0);
uniform vec4 lit_color : source_color = vec4(1.0, 0.62, 0.2, 1.0);
uniform float lit_share : hint_range(0.0, 1.0) = 0.3;   // how many windows have a light on
uniform float glow = 1.5;

varying flat float lit;
varying flat float seed;

void vertex() {
	// One roll per window: the building's place plus the window's number (merge_props.gd, vertex red).
	seed = sc_hash(floor(MODEL_MATRIX[3].xz * 2.0 + 0.5) + floor(COLOR.r * 255.0 + 0.5));
	lit = step(1.0 - lit_share, seed);
}

void fragment() {
	sc_occlusion_fade(FRAGCOORD.xy, PROJECTION_MATRIX);
	vec2 f = fract(UV * vec2(3.0, 2.0));
	vec2 pane = fract(f * vec2(2.0, 3.0));
	vec2 id = floor(f * vec2(2.0, 3.0));
	float frame = step(min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)), 0.07);
	float bars = step(min(min(pane.x, 1.0 - pane.x) * 0.5, min(pane.y, 1.0 - pane.y) * 0.34), 0.03);
	float ink = max(frame, bars);
	float h = sc_hash(id + seed * 50.0);
	vec3 dark = glass_color.rgb * (0.7 + 0.6 * floor(h * 3.0) / 2.0);
	dark += vec3(0.05, 0.045, 0.09) * step(0.62, fract(f.x * 0.9 + f.y * 0.7));        // a brushed glint
	vec3 warm = lit_color.rgb * (0.72 + 0.4 * floor(h * 3.0) / 2.0) * mix(1.0, 1.35, step(f.y, 0.62) * step(0.35, f.y));
	ALBEDO = mix(mix(dark, vec3(0.05), lit), vec3(0.02, 0.012, 0.025), ink);
	EMISSION = warm * glow * lit * (1.0 - ink);
	ROUGHNESS = 1.0;
}
