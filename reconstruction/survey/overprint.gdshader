shader_type canvas_item;
render_mode unshaded;
uniform vec2 at=vec2(800.,440.);
uniform float weight : hint_range(0.0,1.0) = 0.;
uniform bool sun=false;
uniform bool through=false;
uniform float phase=0.;
void fragment(){
    vec2 screen=vec2(1600.,900.);
    vec2 ray=UV*screen-at;
    vec2 p=vec2(.5)+ray/vec2(1200.,430.)+vec2(.025*sin(phase*.63),0.0);
    vec4 col=texture(TEXTURE,clamp(p,vec2(0.),vec2(1.)));
    float rim=through ? 1.-smoothstep(207.,341.,length(ray)) : 1.-smoothstep(141.,187.,length(ray));
    float gleam=max(.0,sin((ray.x+.52*ray.y)*.038));
    float shaft=sun ? smoothstep(0.,.75,-ray.y/410.)*(.1+.26*gleam)*exp(-abs(ray.x+.52*ray.y)/89.) : 0.;
    vec3 sepia=mix(vec3(.8,.69,.46)*dot(col.rgb,vec3(.36,.5,.14)),col.rgb,.80);
    COLOR=vec4(mix(sepia,vec3(1.,.8,.46),min(shaft*4.,1.)),weight*clamp(col.a*rim+shaft,0.,1.));
}
