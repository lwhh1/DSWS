shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

#include "legacy_sprite_sampling.gdshaderinc"

uniform sampler2D normal_map : filter_linear, repeat_enable;
uniform vec4 light_color : source_color;
varying vec4 part_modulate;

void vertex() {
	part_modulate = COLOR;
}

void fragment() {
	vec4 sample_color = texture(TEXTURE, legacy_crisp_uv(UV, TEXTURE_PIXEL_SIZE));
	vec4 base = sample_color * part_modulate;
	vec3 normal = normalize(texture(normal_map, UV * 0.5 + vec2(0.0, mod(TIME, 25.0) * 0.1)).xyz * 2.0 - 1.0);
	vec3 incident = normalize(vec3(2.0 * UV - 1.0, -100.0));
	vec2 offset = refract(incident, normal, 0.7).xy * 0.5;
	vec4 light = sample_color.a > 0.1 ? texture(TEXTURE, UV + offset) : sample_color;
	vec3 emission = light.rgb * light_color.rgb * light.a * light_color.a * part_modulate.a;
	// 将旧版原裁片和同位的 SRC_ALPHA/ONE 流光合成到同一个绘制项。
	COLOR = vec4(base.rgb * base.a + emission, base.a);
}
