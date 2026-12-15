shader_type canvas_item;
render_mode unshaded;
#include "res://case/post/punch.gdshaderinc"

uniform vec4 rim : source_color = vec4(0.32, 0.16, 0.064, 1.);
uniform vec4 lip : source_color = vec4(0.88, 0.64, 0.34, 1.);
uniform bool half_notch = false;

void fragment() {
    vec2 p = (UV - .5) * vec2(128., 68.);
    float d = half_notch ? length(p) - 12. : punch(p);
    float light = smoothstep(-6., 5., p.y + p.x * .04);
    vec3 edge = mix(rim.rgb, lip.rgb, light * .9);
    vec3 inner = mix(vec3(.63,.48,.34),vec3(1.),(1.-smoothstep(-5.,-1.,d)));
    vec3 tint = mix(inner, edge, smoothstep(-1.6,.25,d));
    float alpha = 1. - smoothstep(1.65,3.,d);
    if (half_notch && p.x < 0.) {
        alpha = (1.-smoothstep(7.,12.,abs(p.y))) * smoothstep(-9.,-4.,p.x);
        tint = vec3(1.);
    }
    COLOR = vec4(tint, alpha);
}
