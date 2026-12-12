shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D world : hint_screen_texture, repeat_disable, filter_nearest;
uniform float block_size : hint_range(1.0, 32.0, 1.0) = 1.0;

void fragment() {
    vec2 cell = SCREEN_PIXEL_SIZE * max(1.0, round(block_size));
    vec2 sample_at = (floor(SCREEN_UV / cell) + 0.5) * cell;
    COLOR = textureLod(world, sample_at, 0.0);
}
