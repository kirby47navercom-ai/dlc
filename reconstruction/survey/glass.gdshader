shader_type canvas_item;
render_mode unshaded;
uniform vec2 at=vec2(800.,440.);
uniform float weight : hint_range(0.0,1.0) = 0.;
uniform vec4 hue : source_color = vec4(.31,.84,.86,1.);
void fragment(){
    vec2 ray=UV*vec2(1600.,900.)-at;
    float r=length(ray);
    float edge=smoothstep(266.,1260.,r);
    float ring=smoothstep(2.,0.,abs(r-189.));
    float shine=pow(max(0.,dot(normalize(ray+vec2(.001)),vec2(-.63,-.775))),8.);
    vec3 tint=mix(vec3(.035,.114,.136),hue.rgb,clamp(ring+shine*.3,0.,1.));
    float glass=(.034+.09*shine)*(1.-smoothstep(179.,190.,r));
    COLOR=vec4(tint,(.23*edge+.24*ring+glass)*weight);
}
