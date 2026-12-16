shader_type canvas_item;
render_mode unshaded;

#include "legacy_sprite_sampling.gdshaderinc"

varying vec4 part_modulate;

void vertex() {
	part_modulate = COLOR;
}

void fragment() {
	COLOR = texture(TEXTURE, legacy_crisp_uv(UV, TEXTURE_PIXEL_SIZE)) * part_modulate;
}
