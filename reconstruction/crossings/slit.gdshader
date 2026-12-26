shader_type canvas_item;
render_mode unshaded;
uniform float strength : hint_range(0.,1.) = 0.;
uniform vec2 origin = vec2(.5,.5);
uniform bool sky = false;
// 의회 탑의 천 뒤는 꾸민 맑음이 아니라 흐린 진짜 하늘이다.
uniform float overcast : hint_range(0.,1.) = 0.;
uniform sampler2D dawn : source_color, filter_linear, repeat_disable;
void fragment(){
    vec2 uv=UV;
    vec2 ray=(uv-origin)*vec2(1.78,1.);
    float dist=abs(length(ray)-strength*1.6);
    float rim=(1.-smoothstep(.003,.021,dist))*sin(3.1415926*strength);
    float peak=(1.-smoothstep(.0,.39,dist))*.28;
    float cut=abs(uv.x-.49-.15*uv.y+(uv.y>.19 && uv.y<.25 ? -.039 : .0));
    float fold=strength*.36*(1.-smoothstep(.05,.62,uv.y));
    float lift=sky ? (1.-smoothstep(fold,fold+.003,cut))*(1.-smoothstep(.35,.63,uv.y)) : .0;
    float edge=sky ? (1.-smoothstep(.0,.007,abs(cut-fold)))*(1.-smoothstep(.27,.52,uv.y)) : .0;
    vec3 shade=texture(dawn,vec2(.23+uv.x*.58,uv.y*.82)).rgb;
    float grey=dot(shade,vec3(.3,.59,.11));
    shade=mix(shade,mix(shade,vec3(grey),.72)*vec3(.62,.58,.75)+vec3(.05,.04,.07),overcast);
    vec3 glow=mix(vec3(1.,.8,.41),vec3(.84,1.,.96),rim);
    COLOR=vec4(mix(shade,glow,clamp(1.-lift+edge,.0,1.)),clamp(peak+.83*rim+.65*edge+lift*.91,.0,1.)*smoothstep(0.,.13,strength));
}
