shader_type canvas_item;
// 红色品质辉光：沿用原辉光亮度和透明度，着色为红色。
void fragment() {
	float light = max(COLOR.r, max(COLOR.g, COLOR.b));
	COLOR.rgb = vec3(1.0, 0.22, 0.22) * light;
}