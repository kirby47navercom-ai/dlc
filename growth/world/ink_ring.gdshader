shader_type canvas_item;
render_mode unshaded;

uniform float phase : hint_range(0.0,1.0) = 0.36;
uniform vec4 ink : source_color = vec4(0.39,0.18,0.09,0.91);
uniform vec4 leaf : source_color = vec4(1.0,0.84,0.48,0.97);
uniform float broken : hint_range(0.0,1.0) = 0.32;

float mottling(vec2 p) {
    vec3 a = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
    a += dot(a, a.yzx + 33.33);
    return fract((a.x+a.y) * a.z);
}

void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    float t = 1.0 - pow(1.0-phase,2.0);
    float a = atan(p.y,p.x);
    float dry = 0.5 + sin(7.0*a+0.7)*0.26 + sin(15.0*a)*0.14 + sin(23.0*a)*0.15;
    float grain = mottling(floor(FRAGCOORD.xy * 0.68));
    float d = length(p) - mix(0.33,0.908,t) - 0.023 * (dry + grain - 1.0);
    float width = mix(0.076,0.014,t);
    float body = 1.0-smoothstep(width*0.4,width+0.014,abs(d));
    float echo = 1.0-smoothstep(0.006,0.026,abs(d+0.093));
    float seal = max(body,echo * 0.82);
    float edge = smoothstep(broken-0.18,broken+0.09,0.77*dry+grain*0.31);
    float age = smoothstep(0.0,0.08,phase)*(1.0-smoothstep(0.51,1.0,phase));
    vec4 paint = mix(ink,leaf,smoothstep(-0.017,0.015,d));
    COLOR = vec4(paint.rgb,paint.a*seal*age*edge);
}
