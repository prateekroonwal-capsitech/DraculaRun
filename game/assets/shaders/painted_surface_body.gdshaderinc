// Every painted surface of the levels in one shader: painted_surface.gdshader (solid) and
// painted_surface_fade.gdshader (OCCL_FADE: the camera's see-through dither). Edit the shader here.
//
// One shader on purpose: on a phone each different shader costs 2-12 MB of memory, whatever its length
// (Adreno 618), so a new look is a new `kind`, not a new file. World space, so surfaces tile seamlessly.
// Patterns are baked by tools/paint_ui/surfaces.py: `pattern` holds R = tone, G = light, B = ink.

float sc_hash(vec2 p) {   // sin-free hash: stays stable at mobile float precision
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// 2D coordinates on the face: (horizontal, up) on walls, (x, z) on tops.
vec2 sc_face_uv(vec3 wp, vec3 wn) {
	vec3 a = abs(wn);
	if (a.y > 0.75) return wp.xz;
	return vec2(a.x > a.z ? wp.z : wp.x, wp.y);
}

// Darker, browner near the ground with a ragged top edge; n = a soft noise value (0..1).
vec3 sc_grime_n(vec3 c, vec3 wp, float height, float amount, float n) {
	float g = (1.0 - smoothstep(0.0, height * (0.75 + 0.5 * n), wp.y)) * amount;
	return mix(c, c * vec3(0.62, 0.58, 0.52), g);
}

// Camera occlusion fade (RunCameraController): a building between the camera and Dracula, or a
// tall one over the way ahead, gets occl_fade 0..1 and drops that share of its pixels in a 4x4
// ordered dither (screen-door see-through; stays in the cheap opaque pass on mobile). Only in the
// perspective camera view: the sun's orthographic shadow pass keeps the full shadow.
instance uniform float occl_fade : hint_range(0.0, 1.0) = 0.0;

// Only the *_fade shaders define OCCL_FADE: a shader that can discard loses early depth
// rejection on mobile GPUs, so solid buildings compile without it.
void sc_occlusion_fade(vec2 frag, mat4 proj) {
#ifdef OCCL_FADE
	if (occl_fade <= 0.0 || proj[3][3] != 0.0) {
		return;
	}
	float bayer[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
	ivec2 p = ivec2(mod(frag, 4.0));
	if ((bayer[p.x + p.y * 4] + 0.5) / 16.0 < occl_fade) {
		discard;
	}
#endif
}

// 0 cobbles, 1 cut stone, 2 plaster, 3 roof, 4 wood, 5 window, 6 trodden earth, 7 plain prop.
// 8 = a whole prop in one draw (a house was 8): each corner carries its kind in the vertex colour's green, +10 for the
// second wood or plain prop, 8 for a poster. tools/merge_props.gd writes these meshes and their materials.
uniform int kind : hint_range(0, 8) = 0;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;     // painted/stones or earth
uniform sampler2D roof_pattern : repeat_enable, filter_linear_mipmap;   // painted/tiles or thatch
uniform sampler2D poster : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;   // painted/noise.png: soft / finer / grit

uniform vec4 stone_color : source_color = vec4(0.62, 0.5, 0.5, 1.0);
uniform vec4 stone_color_alt : source_color = vec4(0.47, 0.38, 0.45, 1.0);
uniform vec4 joint_color : source_color = vec4(0.17, 0.11, 0.17, 1.0);
uniform vec2 stone_size = vec2(0.82, 0.56);
uniform vec4 mortar_color : source_color = vec4(0.16, 0.12, 0.2, 1.0);
uniform vec2 block_size = vec2(0.7, 0.35);
uniform float grime_height = 1.2;
uniform float grime_amount : hint_range(0.0, 1.0) = 0.5;
uniform vec2 stone_grime = vec2(1.2, 0.5);   // kind 8: height and amount on the stone; the two above are the plaster's
uniform vec4 plaster_color : source_color = vec4(0.7, 0.6, 0.62, 1.0);
uniform float patchiness : hint_range(0.0, 0.5) = 0.18;
uniform float plinth_height = 0.0;       // stone footing drawn along the ground (m)
uniform float bare_brick : hint_range(0.0, 1.0) = 0.5;   // how much plaster has fallen off
uniform vec4 roof_color : source_color = vec4(0.5, 0.13, 0.15, 1.0);
uniform vec4 roof_color_alt : source_color = vec4(0.36, 0.08, 0.13, 1.0);
uniform float row_height = 0.24;
uniform float tile_width = 0.42;
uniform bool thatch = false;             // straw: `roof_pattern` is thatch.png (4 tiers, 48 straws) instead of tiles.png (8 x 8)
uniform bool house_colors = false;      // crimson, slate or moss from house to house (as on the menu)
uniform vec4 wood_color : source_color = vec4(0.24, 0.16, 0.1, 1.0);
uniform float grain_strength : hint_range(0.0, 0.6) = 0.3;
uniform vec4 wood_color_b : source_color = vec4(0.24, 0.16, 0.1, 1.0);   // _b: kind 8, the second wood or plain prop
uniform float grain_strength_b : hint_range(0.0, 0.6) = 0.3;
uniform vec4 glass_color : source_color = vec4(0.16, 0.13, 0.27, 1.0);
uniform vec4 lit_color : source_color = vec4(1.0, 0.62, 0.2, 1.0);
uniform float lit_share : hint_range(0.0, 1.0) = 0.3;   // how many windows have a light on
uniform float glow = 1.5;
uniform vec4 dirt_color : source_color = vec4(0.42, 0.36, 0.28, 1.0);
uniform vec4 dark_color : source_color = vec4(0.3, 0.26, 0.21, 1.0);
uniform vec4 grass_color : source_color = vec4(0.33, 0.36, 0.22, 1.0);
uniform float patch_size = 3.0;
uniform float grass_amount : hint_range(0.0, 1.0) = 0.35;
uniform vec4 color : source_color = vec4(0.5, 0.4, 0.3, 1.0);
uniform vec2 stroke = vec2(0.3, 0.3);
uniform float contrast : hint_range(0.0, 0.6) = 0.24;
uniform float ink_edge : hint_range(0.0, 0.6) = 0.3;    // width of the inked silhouette
uniform float cracks : hint_range(0.0, 1.0) = 0.0;       // inked lines between the strokes
uniform vec4 color_b : source_color = vec4(0.5, 0.4, 0.3, 1.0);
uniform vec2 stroke_b = vec2(0.3, 0.3);
uniform float contrast_b : hint_range(0.0, 0.6) = 0.24;
uniform float ink_edge_b : hint_range(0.0, 0.6) = 0.3;
uniform float cracks_b : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;
varying vec3 world_n;
varying vec2 aux;           // roof: x = metres along the eaves; wood: along / across the beam
varying flat float house;   // 0..1, one value per placed building (windows: one per window)
varying flat int part;      // what is painted here: `kind`, or the corner's own with kind 8

// The level's fog, worked out per corner: Godot's own does it per pixel, up to 3.8 ms a frame on a Snapdragon 720G.
// ShadowRunFeature copies both from the level's Environment (Project Settings > Shader Globals: what the editor shows).
global uniform vec4 haze_color;   // rgb, a = density
global uniform vec3 haze_range;   // begin, end (m), curve
varying float haze;

// Dracula's burn flare (DraculaController): xyz = where, w = energy, 0 = not burning. Worked out here, per pixel and only while
// he burns, because the engine's lights are per corner (force_vertex_shading) and a floor tile has four.
global uniform vec4 burn_light;

// The house somebody lives in (RunFeedback): xy = its place (x, z), z = 1 while there is one, w = 1 all its lights on, 0 off.
global uniform vec4 watched_house;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	haze = haze_color.a * pow(smoothstep(haze_range.x, haze_range.y, distance(world_pos, CAMERA_POSITION_WORLD)), haze_range.z);
	aux = vec2(0.0);
	part = kind == 8 ? int(COLOR.g * 255.0 + 0.5) : kind;
	// Windows add their own number (merge_props.gd, vertex red).
	house = sc_hash(floor(MODEL_MATRIX[3].xz * 2.0 + 0.5) + (part == 5 ? floor(COLOR.r * 255.0 + 0.5) : 0.0));
	if (part == 5 && watched_house.z > 0.5 && distance(MODEL_MATRIX[3].xz, watched_house.xy) < 0.3) house = watched_house.w;
	if (part == 3) {
		vec2 hn = world_n.xz;
		aux.x = length(hn) > 0.05 ? dot(world_pos.xz, normalize(vec2(-hn.y, hn.x))) : world_pos.x;
	} else if (part == 4 || part == 14) {
		vec3 a = abs(VERTEX);
		vec3 p = VERTEX;
		if (a.x >= a.y && a.x >= a.z) aux = vec2(p.x, p.y + p.z);
		else if (a.y >= a.z) aux = vec2(p.y, p.x + p.z);
		else aux = vec2(p.z, p.x + p.y);
	}
}

// p: metres on the surface, +y = towards the light side. size: mean stone.
vec3 ps_stones(vec2 p, vec2 size, vec3 tone_a, vec3 tone_b, vec3 ink) {
	vec3 t = texture(pattern, vec2(p.x, -p.y) / (size * vec2(8.0, 12.0))).rgb;
	return mix(ink, mix(tone_a, tone_b, t.r) * (0.4 + 1.2 * t.g), t.b);
}

// (Godot does not let a parameter share a varying's name: wp = world_pos, wn = world_n, ax = aux, roll = house.)
// Streets. The camera never yaws: left / far edges of a stone are its lit ones, as on the menu's road.
vec3 cobbles(vec3 wp) {
	return ps_stones(vec2(wp.x, -wp.z), stone_size, stone_color.rgb, stone_color_alt.rgb, joint_color.rgb);
}

// Cut-stone walls: uneven blocks, ink joints, lit top edges.
vec3 cut_stone(vec3 wp, vec3 wn) {
	vec3 c = ps_stones(sc_face_uv(wp, wn), block_size, stone_color.rgb, stone_color_alt.rgb, mortar_color.rgb);
	vec2 grime = kind == 8 ? stone_grime : vec2(grime_height, grime_amount);
	return sc_grime_n(c, wp, grime.x, grime.y, 0.5);
}

// Flat brush steps, patches fallen off the bricks, an optional stone footing; the wash differs per house.
vec3 plaster(vec3 wp, vec3 wn, float roll) {
	vec2 uv = sc_face_uv(wp, wn);
	// Each house its own wash: warm cream, rose, lilac.
	vec3 wash = roll < 0.4 ? vec3(1.06, 1.0, 0.9) : (roll < 0.72 ? vec3(1.06, 0.9, 0.92) : vec3(0.9, 0.9, 1.08));
	float big = texture(noise_tex, uv * 0.55 / 16.0 + roll * 3.7).r;
	float mid = texture(noise_tex, uv * 2.6 / 32.0 + 0.31).g;
	float tone = big * 0.65 + mid * 0.35;
	vec3 c = plaster_color.rgb * wash;
	c *= 1.0 - patchiness * (step(0.52, tone) + step(0.68, tone)) * 0.75;                     // flat brush steps
	c *= 1.0 + patchiness * 0.5 * (1.0 - step(0.3, tone));
	// Fallen plaster (or the footing): bricks with ink joints, and an inked ragged edge.
	float hole = big + (mid - 0.5) * 0.34 - (1.0 - bare_brick * 0.36);
	float foot = plinth_height > 0.0 ? (plinth_height - uv.y) * 2.0 + (mid - 0.5) * 0.1 : -1.0;
	float open = max(hole, foot);
	bool foot_here = foot > hole;
	vec3 brick = ps_stones(uv, foot_here ? vec2(0.62, 0.32) : vec2(0.42, 0.22),
			foot_here ? vec3(0.24, 0.19, 0.31) : vec3(0.3, 0.13, 0.12), foot_here ? vec3(0.16, 0.12, 0.22) : vec3(0.2, 0.09, 0.11), vec3(0.02, 0.012, 0.025));
	float side = step(abs(wn.y), 0.75);
	c = mix(c, vec3(0.02, 0.012, 0.025), 0.75 * step(-0.05, open) * side);
	c = mix(c, brick, step(0.0, open) * side);
	return sc_grime_n(c, wp, grime_height, grime_amount, mid);
}

// Rounded tiles with inked lips, or tiers of straw. Rows follow world height: any slope works.
vec3 roof(vec3 wp, vec2 ax, float roll) {
	vec3 a = roof_color.rgb;
	vec3 b = roof_color_alt.rgb;
	if (house_colors && roll > 0.45) {
		a = roll < 0.75 ? vec3(0.085, 0.12, 0.26) : vec3(0.1, 0.17, 0.115);
		b = roll < 0.75 ? vec3(0.05, 0.07, 0.18) : vec3(0.06, 0.11, 0.08);
	}
	vec2 span = thatch ? vec2(4.4, row_height * 4.0) : vec2(tile_width, row_height) * 8.0;
	vec3 t = texture(roof_pattern, vec2(ax.x, -wp.y) / span + roll * 5.3).rgb;
	return mix(vec3(0.022, 0.012, 0.028), mix(a, b, t.r) * (0.4 + 1.2 * t.g), t.b);
}

// Planks: long brush strokes in flat steps with a few inked cracks.
vec3 wood(vec2 ax, vec3 tint, float grain) {
	vec4 n = texture(noise_tex, vec2(ax.x * 1.3, ax.y * 22.0) / 16.0);
	float g = n.r;
	float tone = n.g;
	vec3 c = tint * (1.0 - grain * 0.6 * step(0.5, g) + grain * 0.7 * step(0.76, g));
	c *= 1.0 - 0.14 * step(0.55, tone);
	c = mix(c, vec3(0.02, 0.012, 0.02), 0.75 * (1.0 - smoothstep(0.1, 0.15, g)));
	return c;
}

// Inked frame, glazing bars and uneven old panes, some lit. BoxMesh UVs give each face a third by a half.
vec3 window(vec2 uv, float roll, out vec3 emission) {
	float seed = roll;
	float lit = step(1.0 - lit_share, seed);
	vec2 f = fract(uv * vec2(3.0, 2.0));
	vec2 pane = fract(f * vec2(2.0, 3.0));
	vec2 id = floor(f * vec2(2.0, 3.0));
	float frame = step(min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)), 0.07);
	float bars = step(min(min(pane.x, 1.0 - pane.x) * 0.5, min(pane.y, 1.0 - pane.y) * 0.34), 0.03);
	float ink = max(frame, bars);
	float h = sc_hash(id + seed * 50.0);
	vec3 dark = glass_color.rgb * (0.7 + 0.6 * floor(h * 3.0) / 2.0);
	dark += vec3(0.05, 0.045, 0.09) * step(0.62, fract(f.x * 0.9 + f.y * 0.7));        // a brushed glint
	vec3 warm = lit_color.rgb * (0.72 + 0.4 * floor(h * 3.0) / 2.0) * mix(1.0, 1.35, step(f.y, 0.62) * step(0.35, f.y));
	emission = warm * glow * lit * (1.0 - ink);
	return mix(mix(dark, vec3(0.05), lit), vec3(0.02, 0.012, 0.025), ink);
}

// Trodden earth: flat steps, pebbles, grass with an inked, ragged border. The grass noise has another
// scale, which hides that the earth repeats.
vec3 earth(vec3 wp) {
	vec2 p = vec2(wp.x, wp.z);
	vec3 t = texture(pattern, p / 10.0).rgb;
	vec3 n = texture(noise_tex, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (patch_size * 16.0)).rgb;
	vec3 c = mix(dirt_color.rgb, dark_color.rgb, t.r) * (0.4 + 1.2 * t.g);
	float g = n.r * 0.75 + n.g * 0.25 + (n.b - 0.5) * 0.16 - (1.0 - grass_amount * 0.95);
	c = mix(c, vec3(0.05, 0.035, 0.05), 0.6 * step(-0.018, g));
	c = mix(c, grass_color.rgb * (0.86 + 0.32 * step(0.5, n.b)), step(0.0, g));
	return c * (0.2 + 0.8 * t.b);
}

// Leaves, hay, barrels, crates, canvas: flat brush steps, round shapes get an inked edge.
vec3 prop(vec3 wp, vec3 wn, float facing, bool b) {
	vec3 a = abs(wn);
	vec2 p = a.y > 0.8 ? wp.xz : vec2(a.x > a.z ? wp.z : wp.x, wp.y);
	float n = texture(noise_tex, p / (b ? stroke_b : stroke) / 16.0).r;
	float k = b ? contrast_b : contrast;
	vec3 c = (b ? color_b : color).rgb * (1.0 - k * (1.0 - step(0.4, n)) + k * 1.2 * step(0.64, n));
	c *= 0.86 + 0.24 * step(0.25, wn.y);              // tops catch the sky
	vec3 ink = vec3(0.02, 0.012, 0.025);
	c = mix(c, ink, (b ? cracks_b : cracks) * (1.0 - smoothstep(0.12, 0.17, n)));
	float side = 1.0 - clamp(facing, 0.0, 1.0);
	float edge = b ? ink_edge_b : ink_edge;
	return mix(c, ink, 0.85 * smoothstep(1.0 - edge, 1.0 - edge * 0.7, side) * step(0.001, edge));
}

// A torn paper on a plastered wall: past its edge the wall goes on (no discard needed).
vec3 paper(vec2 uv, vec3 wp, vec3 wn, float roll) {
	vec4 t = texture(poster, uv);
	return t.a < 0.5 ? plaster(wp, wn, roll) : t.rgb;
}

void fragment() {
	sc_occlusion_fade(FRAGCOORD.xy, PROJECTION_MATRIX);
	vec3 emission = vec3(0.0);
	vec3 c;
	if (part == 0) c = cobbles(world_pos);
	else if (part == 1) c = cut_stone(world_pos, world_n);
	else if (part == 2) c = plaster(world_pos, world_n, house);
	else if (part == 3) c = roof(world_pos, aux, house);
	else if (part == 4 || part == 14) c = part == 4 ? wood(aux, wood_color.rgb, grain_strength) : wood(aux, wood_color_b.rgb, grain_strength_b);
	else if (part == 5) c = window(UV, house, emission);
	else if (part == 6) c = earth(world_pos);
	else if (part == 8) c = paper(UV, world_pos, world_n, house);
	else c = prop(world_pos, world_n, dot(NORMAL, VIEW), part == 17);
	if (burn_light.w > 0.0) {   // the same sums as Godot's OmniLight3D with range 4.5
		vec3 to = burn_light.xyz - world_pos;
		float d = max(length(to), 0.05);
		float edge = max(1.0 - pow(d / 4.5, 4.0), 0.0);
		emission += c * vec3(1.0, 0.214, 0.0137) * burn_light.w * edge * edge / d * max(dot(normalize(world_n), to / d), 0.0);
	}
	ALBEDO = c;
	EMISSION = emission;
	ROUGHNESS = 1.0;
	FOG = vec4(haze_color.rgb, haze);
}
