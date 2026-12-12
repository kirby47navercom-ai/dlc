shader_type canvas_item;
render_mode unshaded;
#include "res://case/post/punch.gdshaderinc"

uniform float gleam : hint_range(0.,1.) = 0.;
uniform bool buckle_only = true;
uniform bool painted = true;
uniform vec2 atlas_origin = vec2(635.,88.);

void fragment() {
    vec2 point = UV * vec2(textureSize(TEXTURE,0)) - atlas_origin;
    if (buckle_only && point.y > 288.) { discard; }
    vec4 leather = perforate(COLOR,leather_point(point),gleam);
    if (!painted) { leather.rgb = vec3(dot(leather.rgb,vec3(.26,.62,.12))); }
    COLOR = leather;
}
