shader_type spatial;
// Burn-to-ash death: swapped in for Dracula's body materials (not his cloak). Everything below
// `burn_height` (m above his feet) is gone; a glowing edge and a charred band sit above it.

uniform vec4 albedo : source_color = vec4(0.16, 0.16, 0.18, 1.0);
uniform vec4 char_color : source_color = vec4(0.03, 0.025, 0.02, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.4, 0.06, 1.0);
uniform float edge_energy = 7.0;
uniform float edge_width = 0.07;
uniform float char_width = 0.5;
uniform float raggedness = 0.16;
uniform float burn_height = -1.0;

varying vec3 model_pos;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.55);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(0.0, 1.0, fract(p));
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	model_pos = VERTEX;
}

void fragment() {
	float above = model_pos.y + (noise(model_pos * 14.0) - 0.5) * 2.0 * raggedness - burn_height;
	if (above < 0.0) {
		discard;
	}
	float burnt = 1.0 - smoothstep(0.0, char_width, above);
	ALBEDO = mix(albedo.rgb, char_color.rgb, burnt);
	ROUGHNESS = 0.8;
	EMISSION = edge_color.rgb * edge_energy * (1.0 - smoothstep(0.0, edge_width, above));
}
