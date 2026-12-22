shader_type spatial;

// Trodden earth beside and between the houses, painted like the globe menu: flat steps, pebbles, grass
// with an inked, ragged border. Two texture lookups: painted/earth.png (10 m tile; R = tone, G = light,
// B = ink) and painted/noise.png for the grass, whose other scale hides that the earth repeats.

uniform sampler2D earth : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;   // painted/noise.png: soft / finer / grit
uniform vec4 dirt_color : source_color = vec4(0.42, 0.36, 0.28, 1.0);
uniform vec4 dark_color : source_color = vec4(0.3, 0.26, 0.21, 1.0);
uniform vec4 grass_color : source_color = vec4(0.33, 0.36, 0.22, 1.0);
uniform float patch_size = 3.0;
uniform float grass_amount : hint_range(0.0, 1.0) = 0.35;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(world_pos.x, world_pos.z);
	vec3 t = texture(earth, p / 10.0).rgb;
	vec3 n = texture(noise_tex, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (patch_size * 16.0)).rgb;
	vec3 c = mix(dirt_color.rgb, dark_color.rgb, t.r) * (0.4 + 1.2 * t.g);
	float g = n.r * 0.75 + n.g * 0.25 + (n.b - 0.5) * 0.16 - (1.0 - grass_amount * 0.95);
	c = mix(c, vec3(0.05, 0.035, 0.05), 0.6 * step(-0.018, g));
	c = mix(c, grass_color.rgb * (0.86 + 0.32 * step(0.5, n.b)), step(0.0, g));
	ALBEDO = c * (0.2 + 0.8 * t.b);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
