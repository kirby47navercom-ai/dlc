shader_type canvas_item;
render_mode unshaded;
#include "res://art/field_ink.gdshaderinc"
varying vec4 tint;
void vertex() {
    tint = COLOR;
    ink_step = pad_ink(VERTEX, UV, VERTEX_ID % 4, TEXTURE_PIXEL_SIZE, length(MODEL_MATRIX[0].xy));
}
void fragment() {
    vec2 uv = UV;
    vec4 tex = texture(TEXTURE, uv);
    tex.rgb = field_palette(tex.rgb);
    #include "res://art/field_edge.gdshaderinc"
}
