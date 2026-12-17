// Snaps the rendered frame to the game palette with 4x4 ordered dithering,
// so lit 3D surfaces and hand-made sprites read as one piece of pixel art.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec3 palette[80];
uniform int palette_size = 1;
uniform float dither_amount : hint_range(0.0, 1.0) = 0.9;
uniform float lift = 1.0;
// First-person cinematic grade; tactical view keeps original readability.
uniform float cinematic : hint_range(0.0, 1.0) = 0.0;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

float dist2(vec3 a, vec3 b) {
	vec3 d = a - b;
	return dot(d * d, vec3(0.3, 0.59, 0.11));
}

void fragment() {
	vec3 c = clamp(texture(screen_tex, SCREEN_UV).rgb * lift, 0.0, 1.0);
	vec2 edge = (SCREEN_UV - vec2(0.5)) * vec2(1.25, 1.0);
	float vignette = 1.0 - 0.27 * smoothstep(0.28, 0.78, length(edge));
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 grade = c + (1.0 - smoothstep(0.08, 0.65, luma)) * vec3(-0.009, 0.004, 0.025);
	grade *= vignette;
	grade = mix(grade, grade * grade * (3.0 - 2.0 * grade), 0.12);
	c = clamp(mix(c, grade, cinematic), 0.0, 1.0);
	float best = 1e9;
	float second = 1e9;
	vec3 a = c;
	vec3 b = c;
	for (int i = 0; i < palette_size; i++) {
		float d = dist2(c, palette[i]);
		if (d < best) {
			second = best;
			b = a;
			best = d;
			a = palette[i];
		} else if (d < second) {
			second = d;
			b = palette[i];
		}
	}
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	float t = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0;
	float da = sqrt(best);
	float db = sqrt(second);
	float ratio = da / max(da + db, 1e-5);
	COLOR = vec4(ratio * dither_amount > t ? b : a, 1.0);
}
