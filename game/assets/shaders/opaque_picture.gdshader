// opaque_picture: a picture that hides everything behind it (a level's 3D view, the menu's sky).
// Without blending and 2D lights a full screen of it takes a Samsung M20 5 ms instead of 7 (2026-12-24).
shader_type canvas_item;
render_mode unshaded, blend_disabled;

void fragment() {
	COLOR = vec4(textureLod(TEXTURE, UV, 0.0).rgb, 1.0);
}
