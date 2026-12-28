shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled, blend_mix;

// Detection meter above a villager's head: a billboarded quad drawing an eye that fills
// from the bottom as the villager notices Dracula (white → amber → red).
// `fill` and `meter_alpha` are per-instance, set by VillagerController.

instance uniform float fill = 0.0;
instance uniform float meter_alpha = 1.0;

uniform vec4 empty_color : source_color = vec4(0.08, 0.06, 0.1, 0.75);
uniform vec4 low_color : source_color = vec4(1.0, 0.92, 0.6, 1.0);
uniform vec4 high_color : source_color = vec4(1.0, 0.52, 0.12, 1.0);
uniform vec4 full_color : source_color = vec4(0.95, 0.12, 0.08, 1.0);
uniform vec4 outline_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);

// hidden = true: the "hidden" icon above Dracula's hiding spot: a closed eye (lid arc + lashes) on a dark
// disc, billboarded. `time_left` (0..1, per instance) draws a ring that empties when the
// hiding spot has a max hide time; 1 = full ring (unlimited).
// In one shader with the meter because each shader costs a phone 2-12 MB.
uniform bool hidden = false;
// burn = true: the ring over Dracula's head in the sun; `time_left` is how far he is burnt, ring_color to icon_color.
uniform bool burn = false;
instance uniform float time_left = 1.0;
instance uniform float icon_alpha = 1.0;

uniform vec4 disc_color : source_color = vec4(0.1, 0.06, 0.14, 0.8);
uniform vec4 icon_color : source_color = vec4(0.82, 0.76, 1.0, 1.0);
uniform vec4 ring_color : source_color = vec4(0.82, 0.76, 1.0, 1.0);

void vertex() {
	// Spherical billboard, keeps the quad's size.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	if (burn) {
		float r = length(p);
		if (r > 1.0 || r < 0.5) {
			discard;
		}
		bool lit = r > 0.6 && r < 0.9 && fract(atan(p.x, p.y) / 6.2831853 + 1.0) <= time_left;
		vec4 col = lit ? vec4(mix(ring_color.rgb, icon_color.rgb, time_left), 1.0) : disc_color;
		ALBEDO = col.rgb;
		ALPHA = col.a;
	} else if (hidden) {
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		vec4 col = disc_color;
		// Remaining-time ring (clockwise from the top).
		float a = fract(atan(p.x, p.y) / 6.2831853 + 1.0);
		if (r > 0.84 && a <= time_left) {
			col = ring_color;
		}
		// Closed eye: a downward lid arc...
		float lid = abs(length(p - vec2(0.0, 0.55)) - 0.62);
		if (lid < 0.07 && p.y < 0.12 && abs(p.x) < 0.52) {
			col = icon_color;
		}
		// ...with three lashes.
		for (int i = -1; i <= 1; i++) {
			vec2 base = vec2(float(i) * 0.3, -0.05 - (i == 0 ? 0.03 : 0.0));
			vec2 dir = normalize(vec2(float(i) * 0.5, -1.0));
			vec2 q = p - base;
			float along = dot(q, dir);
			float across = abs(dot(q, vec2(-dir.y, dir.x)));
			if (along > 0.0 && along < 0.22 && across < 0.05) {
				col = icon_color;
			}
		}
		ALBEDO = col.rgb;
		ALPHA = col.a * icon_alpha;
	} else {
		// Almond eye: intersection of two circles.
		float d1 = length(p - vec2(0.0, -0.62)) - 1.05;
		float d2 = length(p - vec2(0.0, 0.62)) - 1.05;
		float eye = max(d1, d2);
		if (eye > 0.06) {
			discard;
		}
		float level = (p.y + 0.43) / 0.86;   // 0 at the bottom of the eye, 1 at the top
		vec3 fill_col = fill >= 0.999 ? full_color.rgb : mix(low_color.rgb, high_color.rgb, fill);
		vec4 col = level <= fill ? vec4(fill_col, 1.0) : empty_color;
		// Pupil.
		if (length(p) < 0.17) {
			col = vec4(0.05, 0.03, 0.05, 1.0);
		}
		// Outline.
		if (eye > -0.06) {
			col = outline_color;
		}
		ALBEDO = col.rgb;
		ALPHA = col.a * meter_alpha;
	}
}
