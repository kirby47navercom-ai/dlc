shader_type canvas_item;
render_mode unshaded;

// This small pass sits directly after Resolution, before the optics'
// BackBufferCopy. It reads the same untouched street as the pixel filter.
uniform sampler2D original : hint_screen_texture, repeat_disable, filter_nearest;
uniform float weight : hint_range(0.,1.) = 0.0;
uniform bool painted = false;
uniform vec4 hero = vec4(0.);
uniform vec4 owl = vec4(0.);
uniform vec4 resident = vec4(0.);

float clear_of(vec2 p, vec4 box) {
    vec2 distance_to_box = abs(p - box.xy) - box.zw;
    return smoothstep(.0,.12,max(distance_to_box.x,distance_to_box.y));
}

void fragment() {
    vec2 p = UV*2.0-1.0;
    float extent = dot(p,p);
    float ink = 1.0-smoothstep(.38,1.0,extent);
    ink *= clear_of(UV,hero) * clear_of(UV,owl) * clear_of(UV,resident);
    vec3 detail = textureLod(original, SCREEN_UV, 0.0).rgb;
    if (!painted) {detail=vec3(dot(detail,vec3(.26,.62,.12)));}
    COLOR=vec4(detail,weight*ink);
}
