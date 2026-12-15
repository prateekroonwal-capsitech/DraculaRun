// canvas_ui_globe_ground: draws the Home map's little planet. Wraps the tileable village ground
// (globe/ground.svg) round a sphere seen from the front, lit by the moon, with a soft halo.
// Target: Mobile renderer, one full-screen rect, one texture sample per pixel, no branches.
// Must match GlobeMap.gd: a ground point at road distance t and tile x sits at longitude
// lam = (x - tile.x / 2) / r_world and latitude phi = (t - scroll) / r_world; on screen it is
// centre + radius * (sin(lam), -cos(lam) * sin(phi)).
shader_type canvas_item;

group_uniforms ground;
uniform sampler2D ground : source_color, repeat_enable, filter_linear;
uniform vec2 tile = vec2(1600.0, 1240.0);           // ground.svg size, world units
uniform float r_world = 600.0;                       // world units per radian round the globe
group_uniforms;

group_uniforms projection;                           // written by GlobeMap.gd every frame
uniform vec2 rect_size = vec2(1080.0, 1920.0);
uniform vec2 centre = vec2(540.0, 850.0);            // globe centre, pixels
uniform float radius = 600.0;                        // globe radius, pixels
uniform float scroll = 0.0;                          // road distance at the globe's centre
group_uniforms;

group_uniforms look;
uniform vec3 light_dir = vec3(0.45, 0.55, 0.7);      // moonlight, from the top right, towards us
uniform float ambient : hint_range(0.0, 1.0) = 0.58;
uniform vec4 rim : source_color = vec4(1.0, 0.78, 0.45, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.35;
uniform vec4 halo : source_color = vec4(0.55, 0.36, 0.78, 1.0);
uniform float halo_width : hint_range(0.0, 0.3) = 0.07;   // share of the radius
group_uniforms;

const float EDGE_SOFT = 0.006;   // antialiased outline width, share of the radius

void fragment() {
	vec2 q = (UV * rect_size - centre) / radius;      // unit disc; y points down
	float len = length(q);
	float z = sqrt(max(0.0, 1.0 - len * len));        // facing the camera
	float lam = asin(clamp(q.x, -1.0, 1.0));
	float phi = atan(-q.y, z);
	vec2 uv = vec2(0.5 + lam * r_world / tile.x, 1.0 - (scroll + phi * r_world) / tile.y);
	vec3 g = texture(ground, uv).rgb;
	vec3 n = vec3(q.x, -q.y, z);
	float lit = ambient + (1.0 - ambient) * max(dot(n, normalize(light_dir)), 0.0);
	vec3 col = mix(g * lit, rim.rgb, smoothstep(0.86, 1.0, len) * rim_strength * max(dot(n.xy, normalize(light_dir.xy)), 0.0));
	float inside = 1.0 - smoothstep(1.0 - EDGE_SOFT, 1.0, len);
	float glow = (1.0 - smoothstep(1.0, 1.0 + halo_width, len)) * 0.55;
	COLOR = mix(vec4(halo.rgb, glow), vec4(col, 1.0), inside);
}
