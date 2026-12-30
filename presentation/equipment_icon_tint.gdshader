shader_type canvas_item;
render_mode unshaded;

#include "legacy_sprite_sampling.gdshaderinc"

uniform float hue_shift = 0.0;
uniform float saturation_mul = 1.0;
uniform float brightness_mul = 1.0;

varying vec4 part_modulate;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void vertex() {
	part_modulate = COLOR;
}

void fragment() {
	vec4 sampled = texture(TEXTURE, legacy_crisp_uv(UV, TEXTURE_PIXEL_SIZE)) * part_modulate;
	vec4 output = sampled;
	if (sampled.a > 0.001) {
		vec3 hsv = rgb2hsv(sampled.rgb);
		hsv.x = fract(hsv.x + hue_shift);
		hsv.y = clamp(hsv.y * saturation_mul, 0.0, 1.0);
		hsv.z = clamp(hsv.z * brightness_mul, 0.0, 1.0);
		output = vec4(hsv2rgb(hsv), sampled.a);
	}
	COLOR = output;
}
