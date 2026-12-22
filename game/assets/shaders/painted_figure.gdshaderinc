// Painted people (villagers): two flat tones lit from the top left of the screen, like the menu's
// figures, and an inked silhouette. No noise and no texture: it stays put on a moving body.
// n = NORMAL and v = VIEW, both in view space.
vec3 pf_paint(vec3 c, vec3 n, vec3 v) {
	float l = dot(n, normalize(vec3(-0.45, 0.75, 0.45)));
	float aa = max(fwidth(l), 0.01);
	c *= mix(0.62, 1.0, smoothstep(-0.12 - aa, -0.12 + aa, l));
	c *= mix(1.0, 1.32, smoothstep(0.66 - aa, 0.66 + aa, l));
	float side = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	return mix(c, vec3(0.02, 0.012, 0.025), 0.9 * smoothstep(0.66, 0.78, side));
}
