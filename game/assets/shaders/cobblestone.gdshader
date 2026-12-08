shader_type spatial;
render_mode specular_schlick_ggx;

// Cobblestones for the village road (no textures): staggered rounded stones
// in world space, so road segments tile seamlessly wherever they are placed.

uniform vec4 stone_color : source_color = vec4(0.5, 0.47, 0.44, 1.0);
uniform vec4 stone_color_alt : source_color = vec4(0.38, 0.37, 0.37, 1.0);
uniform vec4 joint_color : source_color = vec4(0.17, 0.16, 0.15, 1.0);
uniform float stone_size = 0.3;
uniform float joint_width : hint_range(0.0, 0.5) = 0.08;
uniform float corner_radius : hint_range(0.0, 0.4) = 0.2;
uniform float dome : hint_range(0.0, 2.0) = 0.8;   // how rounded each stone looks (normal map)

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = world_pos.xz / stone_size;
	float row = floor(uv.y);
	uv.x += mod(row, 2.0) * 0.5;
	vec2 cell = floor(uv);
	vec2 f = fract(uv) - 0.5;
	float h = hash(cell);
	// Rounded stone (slightly varied size per stone); d > 0 = mortar joint.
	float r = corner_radius;
	vec2 q = abs(f) - vec2(0.5 - joint_width - r - 0.03 * h);
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
	vec3 stone = mix(stone_color.rgb, stone_color_alt.rgb, h);
	stone *= 0.9 + 0.2 * hash(cell + 17.0);   // per-stone brightness, so no two neighbours match
	// Rounded edge: tilt the normal outward near each stone's rim, darken the rim a little.
	float rim = 1.0 - smoothstep(0.0, 0.12, -d);
	vec2 out_dir = sign(f) * max(q, 0.0);
	out_dir = length(out_dir) > 1e-4 ? normalize(out_dir) : vec2(0.0);
	bool joint = d > 0.0;
	vec2 tilt = joint ? vec2(0.0) : out_dir * rim * dome;
	NORMAL_MAP = normalize(vec3(tilt.x, -tilt.y, 1.0)) * 0.5 + 0.5;
	ALBEDO = joint ? joint_color.rgb : stone * mix(1.0, 0.8, rim);
	ROUGHNESS = joint ? 1.0 : 0.82;
	// Far away a stone is only a few pixels: fade to the average colour so it doesn't shimmer.
	float far = smoothstep(0.12, 0.3, length(fwidth(uv)));
	ALBEDO = mix(ALBEDO, mix(joint_color.rgb, mix(stone_color.rgb, stone_color_alt.rgb, 0.5), 0.75), far);
	NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5, 0.5, 1.0), far);
}
