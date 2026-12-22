// Painted stonework, as on the globe menu: uneven stones in wobbly rows, ink joints, a lit top-left
// edge and a dark bottom-right one. Baked into painted/stones.png by tools/paint_ui/surfaces.py
// (8 x 12 stones; R = tone, G = light, B = ink), so it costs one texture lookup: worked out per pixel
// it took 7-9 ms a frame on a mid-range phone.
uniform sampler2D stones : repeat_enable, filter_linear_mipmap;

// p: metres on the surface, +y = towards the light side. size: mean stone.
vec3 ps_stones(vec2 p, vec2 size, vec3 tone_a, vec3 tone_b, vec3 ink) {
	vec3 t = texture(stones, vec2(p.x, -p.y) / (size * vec2(8.0, 12.0))).rgb;
	return mix(ink, mix(tone_a, tone_b, t.r) * (0.4 + 1.2 * t.g), t.b);
}
