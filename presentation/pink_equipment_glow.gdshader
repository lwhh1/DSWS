shader_type canvas_item;
// 以原辉光的亮度和透明度着色，避免绿色底图乘粉色后仍残留绿边。
void fragment() {
	float light = max(COLOR.r, max(COLOR.g, COLOR.b));
	COLOR.rgb = vec3(1.0, 0.553, 0.8) * light;
}
