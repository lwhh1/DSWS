shader_type canvas_item;
render_mode unshaded;

varying vec4 painting_modulate;

void vertex() {
	painting_modulate = COLOR;
}

// 提前半级读取细节层，按实际屏幕像素做有限局部对比，保留缩小抗锯齿。
// 只作用于静态模式海报，不改变战斗素材或全局纹理过滤。
void fragment() {
	vec2 pixel = max(abs(dFdx(UV)) + abs(dFdy(UV)), TEXTURE_PIXEL_SIZE);
	vec4 center = texture(TEXTURE, UV, -0.65);
	vec3 neighbors = texture(TEXTURE, UV + vec2(pixel.x, 0.0), -0.65).rgb;
	neighbors += texture(TEXTURE, UV - vec2(pixel.x, 0.0), -0.65).rgb;
	neighbors += texture(TEXTURE, UV + vec2(0.0, pixel.y), -0.65).rgb;
	neighbors += texture(TEXTURE, UV - vec2(0.0, pixel.y), -0.65).rgb;
	vec3 detail = clamp((center.rgb - neighbors * 0.25) * 0.22, vec3(-0.035), vec3(0.035));
	COLOR = painting_modulate * vec4(clamp(center.rgb + detail, vec3(0.0), vec3(1.0)), center.a);
}
