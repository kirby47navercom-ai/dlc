shader_type canvas_item;
render_mode unshaded;
uniform vec4 warm : source_color = vec4(0.996, 0.949, 0.843, 1.0);
uniform vec4 shade : source_color = vec4(0.83, 0.69, 0.44, 1.0);
uniform float tooth : hint_range(0.0,0.11) = .046;
uniform float unveil : hint_range(0.0,1.0) = 1.0;
uniform float edge : hint_range(0.,1.) = 0.55;
uniform sampler2D proof_marks : source_color, filter_linear, repeat_disable;
uniform bool has_marks = false;

float seed(vec2 p) {
    vec3 p3=fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
    p3+=dot(p3,p3.yzx+33.33);
    return fract((p3.x+p3.y)*p3.z);
}
void fragment() {
    vec2 q=fract(UV*6.0);
    vec2 pt=floor(q*vec2(626.,357.));
    float speck=seed(pt);
    float coarse=seed(floor(pt/6.));
    float vig=smoothstep(0.28,0.8,length(q-.5));
    vec3 paper=mix(warm.rgb,shade.rgb,vec3(vig*edge)) + tooth*(speck+.28*coarse-.57);
    vec3 ink=COLOR.rgb;
    if (has_marks) {
        // The transparent print viewport returns premultiplied color.
        vec4 mark=texture(proof_marks,q);
        float wear=.035*speck + .16*smoothstep(.90,1.,speck);
        ink=mix(ink,ink*(1.-mark.a)+mark.rgb,1.-wear);
    }
    float wash=smoothstep(0.66,1.,min(ink.r,min(ink.g,ink.b)));
    float balance=1.-smoothstep(unveil*1.45-.26,unveil*1.45+.08,q.x+.12*q.y+.04*coarse);
    COLOR.rgb=paper*mix(vec3(1.),ink,balance);
    COLOR.rgb=mix(COLOR.rgb,ink,(1.-wash)*balance*.89);
}
