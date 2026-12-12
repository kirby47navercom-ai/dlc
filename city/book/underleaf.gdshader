shader_type canvas_item;
render_mode unshaded, blend_disabled;

#include "res://city/book/leaf.gdshaderinc"

uniform float opacity : hint_range(0.,.55) = .28;

void fragment() {
    vec2 pixel = SCREEN_UV / SCREEN_PIXEL_SIZE - spine;
    vec2 st = vec2((abs(pixel.x)-gutter)/(extent.x-gutter),pixel.y/extent.y+.5);
    float dist = paper_distance(st);
    float d = pixel.x*direction;
    float under = step(gutter,-d)*(1.-smoothstep(-1.,0.,dist));
    vec3 front = textureLod(live,SCREEN_UV,0.).rgb;
    vec3 back = textureLod(previous,SCREEN_UV,0.).rgb;
    vec3 ink = mix(front,back,under);
    // The shadow follows the lifted front edge, including the early corner.
    float v = clamp(st.y,0.,1.);
    vec3 tip = page_arc(1.,v);
    float h = max(0.,tip.y);
    float outer = direction * project_leaf(tip,v).x;
    float shadow_at = outer - 18.*h;
    float softness = mix(42.,14.,h);
    float contact = exp(-abs(d-shadow_at)/softness);
    float penumbra = exp(-abs(d-shadow_at)/(softness*3.));
    float groove = exp(-abs(pixel.x)/29.);
    float inside = (1.-smoothstep(-5.,8.,dist)) * smoothstep(0.,gutter,abs(pixel.x));
    float shade = (.62*contact+.38*penumbra+.32*groove)*opacity*h*inside;
    COLOR = vec4(ink*(1.-shade*vec3(.81,1.,1.17)),1.);
}
