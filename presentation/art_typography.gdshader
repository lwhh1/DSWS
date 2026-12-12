shader_type canvas_item;
render_mode unshaded;

uniform float label_height = 50.0;
varying float local_y;
varying vec4 ink;

void vertex() {
	local_y = VERTEX.y;
	ink = COLOR;
}

void fragment() {
	float t = smoothstep(0.0, 1.0, clamp(local_y / label_height, 0.0, 1.0));
	vec3 gold = mix(vec3(1.0, 0.96, 0.76), vec3(0.94, 0.65, 0.25), t);
	// 描边和阴影使用原深色，只有白色字面染金；整段渐变没有中间暗带。
	float face = step(0.75, min(ink.r, min(ink.g, ink.b)));
	COLOR = vec4(mix(ink.rgb, gold * ink.rgb, face), ink.a * texture(TEXTURE, UV).a);
}
