// 仅收窄放大后的像素过渡；不改变原颜色、裁片边界、轮廓或动画几何。
// 缩小及 1:1 显示保留原线性采样。旋转/非整数缩放保留一屏幕像素的过渡。
vec2 legacy_crisp_uv(vec2 uv, vec2 texel_size) {
	highp vec2 pixel = uv / texel_size;
	highp vec2 footprint = clamp(fwidth(pixel), vec2(0.0001), vec2(1.0));
	highp vec2 shifted = pixel + vec2(0.5);
	highp vec2 blend = clamp((fract(shifted) - vec2(0.5)) / footprint + vec2(0.5), vec2(0.0), vec2(1.0));
	return (floor(shifted) + blend - vec2(0.5)) * texel_size;
}
