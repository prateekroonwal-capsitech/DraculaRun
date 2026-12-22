shader_type spatial;
render_mode specular_disabled;

// Painted look for plain props (leaves, hay, barrels, crates, canvas): the tone falls in flat brush
// steps and round shapes get an inked edge. One noise call. stroke = brush size across / along (m).
uniform vec4 color : source_color = vec4(0.5, 0.4, 0.3, 1.0);
uniform vec2 stroke = vec2(0.3, 0.3);
uniform float contrast : hint_range(0.0, 0.6) = 0.24;
uniform float ink_edge : hint_range(0.0, 0.6) = 0.3;    // width of the inked silhouette
uniform float cracks : hint_range(0.0, 1.0) = 0.0;       // inked lines between the strokes

varying vec3 world_pos;
varying vec3 world_n;

float hash(vec2 p) {   // sin-free hash: stays stable at mobile float precision
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 a = abs(world_n);
	vec2 p = a.y > 0.8 ? world_pos.xz : vec2(a.x > a.z ? world_pos.z : world_pos.x, world_pos.y);
	p /= stroke;
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
	vec3 c = color.rgb * (1.0 - contrast * (1.0 - step(0.4, n)) + contrast * 1.2 * step(0.64, n));
	c *= 0.86 + 0.24 * step(0.25, world_n.y);              // tops catch the sky
	vec3 ink = vec3(0.02, 0.012, 0.025);
	c = mix(c, ink, cracks * (1.0 - smoothstep(0.12, 0.17, n)));
	float side = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(c, ink, 0.85 * smoothstep(1.0 - ink_edge, 1.0 - ink_edge * 0.7, side) * step(0.001, ink_edge));
	ROUGHNESS = 1.0;
}
