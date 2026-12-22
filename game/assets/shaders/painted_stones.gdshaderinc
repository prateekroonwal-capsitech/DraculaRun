// Painted stonework, as on the globe menu: uneven stones in wobbly rows, ink joints, a lit
// top-left edge and a dark bottom-right one, tone in flat brush steps. Mobile renderer.
// Budget: about 5 hashes for the layout + 2 noise calls (8 hashes) per pixel.

float ps_hash(vec2 p) {   // sin-free hash: stays stable at mobile float precision
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float ps_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(ps_hash(i), ps_hash(i + vec2(1.0, 0.0)), f.x),
			mix(ps_hash(i + vec2(0.0, 1.0)), ps_hash(i + vec2(1.0)), f.x), f.y);
}

// p: metres on the surface, +y = towards the light side. size: mean stone. wobble: hand-drawn
// waver of the lines (m). Returns the painted colour; `far` 0..1 = how much to fade to flat.
vec3 ps_stones(vec2 p, vec2 size, float joint, float wobble, float uneven, vec3 tone_a, vec3 tone_b, vec3 ink, out float far) {
	float slow = ps_noise(p * 0.8 / size.y * 0.5);
	float grit = ps_noise(p * 7.0);
	vec2 uv = (p + (slow - 0.5) * wobble) / size;
	far = smoothstep(0.16, 0.42, length(fwidth(p / size)));
	// rows of uneven height
	float row = floor(uv.y);
	float y0 = (ps_hash(vec2(row, 3.7)) - 0.5) * uneven;
	float y1 = 1.0 + (ps_hash(vec2(row + 1.0, 3.7)) - 0.5) * uneven;
	float fy = uv.y - row;
	if (fy < y0) {
		row -= 1.0; fy += 1.0; y1 = 1.0 + y0; y0 = 0.0;
	} else if (fy > y1) {
		row += 1.0; fy -= 1.0; y0 = y1 - 1.0; y1 = 1.0;
	}
	// stones of uneven width in the row
	float x = uv.x + ps_hash(vec2(row, 9.1)) * 7.0;
	float col = floor(x);
	float fx = x - col;
	float x0 = (ps_hash(vec2(col, row)) - 0.5) * uneven * 1.5;
	float x1 = 1.0 + (ps_hash(vec2(col + 1.0, row)) - 0.5) * uneven * 1.5;
	if (fx < x0) {
		col -= 1.0; fx += 1.0; x1 = 1.0 + x0; x0 = 0.0;
	} else if (fx > x1) {
		col += 1.0; fx -= 1.0; x0 = x1 - 1.0; x1 = 1.0;
	}
	vec2 lo = vec2(fx - x0, fy - y0) * size;      // to the left / lower edge (m)
	vec2 hi = vec2(x1 - fx, y1 - fy) * size;      // to the right / upper edge (m)
	vec2 e = min(lo, hi);
	float r = min(size.x, size.y) * 0.28;         // rounded corners
	float d = r - length(max(vec2(r) - e, 0.0)) + (grit - 0.5) * joint * 0.7;
	float aa = max(fwidth(d), 0.002);
	float h = ps_hash(vec2(col, row) + 31.0);
	vec3 c = mix(tone_a, tone_b, floor(h * 4.0) / 3.0);
	c *= 1.0 - 0.13 * step(0.6, grit * 0.6 + slow * 0.4);                               // brush blotches
	float band = joint * 1.5 + 0.015;
	float lit = 1.0 - smoothstep(band - aa, band + aa, min(lo.x, hi.y) - joint + (grit - 0.5) * band);
	float dim = 1.0 - smoothstep(band - aa, band + aa, min(hi.x, lo.y) - joint + (grit - 0.5) * band);
	c = mix(c, c * 0.62, dim);
	c = mix(c, c * 1.32 + 0.03, lit * (1.0 - dim));
	c = mix(ink, c, smoothstep(joint - aa, joint + aa, d));
	return mix(c, mix(ink, mix(tone_a, tone_b, 0.5), 0.8), far);
}
