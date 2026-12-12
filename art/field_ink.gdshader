shader_type canvas_item;
render_mode unshaded;
#include "res://art/field_ink.gdshaderinc"
varying vec4 tint;
void vertex() {
    tint = COLOR;
}
void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    COLOR = vec4(field_palette(tex.rgb), smoothstep(0.34, 0.59, tex.a)) * tint;
}
