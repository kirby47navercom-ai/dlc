shader_type canvas_item;
render_mode unshaded;

// X follows the street. Y is the foreshortened surface of the pavement.
uniform int mark : hint_enum("Boots","Brake","Crossing") = 0;
uniform float beat : hint_range(1.0,8.0) = 3.9;
uniform float prints : hint_range(3.0,12.0,1.0) = 7.0;
uniform vec4 chalk : source_color = vec4(1.0,.86,.52,1.0);
uniform vec4 deep : source_color = vec4(.10,.17,.17,.93);
uniform vec4 second : source_color = vec4(.66,.98,1.,1.0);

float noise(vec2 at) {
    vec3 p=fract(at.xyx*vec3(.1031,.11369,.13787));
    p+=dot(p,p.yzx+19.19);
    return fract((p.x+p.y)*p.z);
}

float sole(vec2 coord, float stride, float offset_y, float direction) {
    float x=coord.x*stride;
    float side=mod(floor(x),2.)*2.-1.;
    vec2 p=vec2((fract(x)-.5)*direction,coord.y-.5-offset_y+side*.092);
    p.x+=p.y*side*.24;
    float toe=length((p-vec2(.122,.0))*vec2(5.1,7.55))-1.;
    float heel=length(max(abs(p+vec2(.165,.0))-vec2(.066,.065),vec2(0.0)))-.036;
    float rib=step(.75,fract((p.x+abs(p.y)*.48)*13.0))*.52;
    float hit=max(1.-smoothstep(-.07,.13,toe),1.-smoothstep(-.014,.016,heel));
    hit*=1.-rib;
    return hit;
}

void fragment(){
    vec2 q=UV;
    float t=fract(TIME/beat);
    float flash=1.-smoothstep(.02,.19,abs(q.x-(t*1.4-.2)));
    float grain=noise(floor(q*vec2(289.,47.)));
    float a;
    float b=0.;
    if(mark==1){
        float d=abs(abs(q.y-.5+.043*sin(q.x*4.4))-.147);
        a=(1.-smoothstep(.008,.067,d))*smoothstep(.02,.62,q.x);
        float grit=noise(floor(q*vec2(162.,22.)));
        a=max(a,step(.845,grit)*smoothstep(.18,.82,q.x)*(1.-smoothstep(.12,.28,d)));
    }else{
        a=sole(q,prints,mark==2 ? (q.x-.5)*.63 : 0.,1.);
        if(mark==2){
            b=sole(vec2(q.x+.038,q.y),prints-2.,(.5-q.x)*.60,-1.);
        }
    }
    vec3 pigment=mix(chalk.rgb,second.rgb,b);
    float embossed=max(a,b);
    float chalk_level=(mark==1 ? .07 : .29)+.30*smoothstep(.43,.8,grain)+.35*flash;
    vec3 color=mix(deep.rgb,pigment,chalk_level);
    float rim=(1.-smoothstep(.009,.08,q.y))+(smoothstep(.92,.991,q.y));
    float opacity=embossed*(.73+.25*grain)*min(1.,.86+flash)*(1.-rim);
    COLOR*=vec4(color,opacity*smoothstep(.0,.053,min(q.x,1.-q.x)));
}
