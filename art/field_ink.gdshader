shader_type canvas_item;
render_mode unshaded;
#include "res://art/field_ink.gdshaderinc"
// The first, colourless print uses a single shade for the moving silhouette.
uniform float paper_tone : hint_range(0.0, 1.0, 0.05) = 0.0;
varying vec4 tint;
void vertex() {
    tint = COLOR;
    ink_step = pad_ink(VERTEX, UV, VERTEX_ID % 4, TEXTURE_PIXEL_SIZE, length(MODEL_MATRIX[0].xy));
}
void fragment() {
    vec2 uv = UV;
    vec4 tex = texture(TEXTURE, uv);
    tex.rgb = paper_tone > 0.0 ? vec3(paper_tone) : field_palette(tex.rgb);
    #include "res://art/field_edge.gdshaderinc"
}
