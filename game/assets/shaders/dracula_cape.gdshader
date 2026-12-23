shader_type spatial;
render_mode specular_disabled;

// The Count's cape, painted like the globe menu: a few broad folds that open towards the hem, soft
// brushed shade in the valleys, and a crimson trim that follows the wavy hem. No drawn lines. The
// folds themselves are in the mesh: tools/dracula/cloak_folds.py shapes them and writes
// UV = (angle round his body, rest height), so the paint stays on the cloth. One noise call.
uniform vec4 color : source_color = vec4(0.25, 0.17, 0.36, 1.0);
uniform vec4 shade_color : source_color = vec4(0.1, 0.06, 0.17, 1.0);
uniform vec4 hem_color : source_color = vec4(0.62, 0.07, 0.13, 1.0);
uniform float hem_height = 0.165;    // m above his feet

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
	float a = (UV.x - 0.5) * PI;
	float y = UV.y * 2.0;
	float n = noise(vec2(a * 5.0, y * 3.0) + 7.0) - 0.5;
	float phase = 9.0 * (a + 0.13 * sin(2.3 * a + 0.7)) + 0.6;                 // fold() in cloak_folds.py
	float open = smoothstep(1.42, 0.2, y + n * 0.25);                         // 0 at the shoulders, 1 at the hem
	float valley = smoothstep(0.1, -0.75, cos(phase) + 0.9 * (1.0 - open) + n * 0.35);
	float light = smoothstep(0.55, 0.95, cos(phase + 0.7) + n * 0.3) * open;    // left flank of each fold
	vec3 c = mix(color.rgb, shade_color.rgb, 0.85 * valley);
	c *= 1.0 + 0.45 * light + n * 0.18;
	float hem = y - hem_height - n * 0.02;
	float aa = max(fwidth(hem), 0.004);
	c = mix(c, hem_color.rgb * (0.95 - 0.5 * valley + 0.25 * light), smoothstep(aa, -aa, hem));
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
