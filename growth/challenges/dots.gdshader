shader_type canvas_item;
render_mode unshaded;

uniform float cell_size : hint_range(1.0, 18.0, 1.0) = 8.0;
varying vec4 tint;

void vertex() {
    tint = COLOR;
}

void fragment() {
    vec2 step_uv = TEXTURE_PIXEL_SIZE * cell_size;
    vec2 center = (floor(UV / step_uv) + 0.5) * step_uv;
    vec4 texel = texture(TEXTURE, center);
    COLOR = vec4(texel.rgb, step(0.48, texel.a)) * tint;
}
