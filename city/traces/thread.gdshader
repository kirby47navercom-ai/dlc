shader_type canvas_item;
render_mode unshaded;

uniform int motif : hint_enum("Sun shaft","Split gear","Door","Cups","Glare") = 0;
uniform vec4 ink : source_color = vec4(1.0,.85,.5,1.0);
uniform vec4 cold : source_color = vec4(.77,1.,1.,1.);
uniform float frequency : hint_range(.0,3.0) = 1.1;
uniform float weight : hint_range(.002,.08) = .03;

float ring(vec2 p,float r) {
    return 1.-smoothstep(weight*.48,weight,abs(length(p)-r));
}

float cog(vec2 p,float r,float angle) {
    float a=atan(p.y,p.x+.00001)+angle;
    float rim=r+r*.24*smoothstep(.28,.52,sin(a*11.));
    return max(ring(p,r*.4),ring(p,rim));
}

float rect(vec2 p,vec2 size) {
    vec2 d=abs(p)-size;
    return 1.-smoothstep(.012,.026,abs(max(d.x,d.y)));
}

void fragment(){
    vec2 p=UV*2.-1.;
    float t=TIME*frequency;
    float a=0.;
    float b=0.;
    if (motif==0){
        float phi=atan(p.y,p.x+.00001)+t*.155;
        a=max(ring(p,.44),ring(p,.53));
        a=max(a,step(.72,sin(phi*14.))*smoothstep(.545,.61,length(p))*(1.-smoothstep(.69,.88,length(p))));
        b=max(ring(p,.14),ring(p,.28));
    }else if(motif==1){
        a=cog(p+vec2(.26,.14),.42,t*.33);
        b=cog(p-vec2(.41,.25),.27,-t*.33);
    }else if(motif==2){
        a=rect(p,vec2(.74,.87));
        a=max(a,.45*rect(p,vec2(.69,.81)));
        a=max(a,.6*rect(p+vec2(.0,.29),vec2(.56,.36)));
        b=ring((p-vec2(.5,.12))*vec2(1.,1.6),.08);
        b=max(b,step(.31,sin(p.x*25.+p.y*32.+t))*rect(p,vec2(.80,.91)));
    }else if(motif==3){
        vec2 side=vec2((abs(p.x)-.48)*2.,p.y);
        a=(1.-smoothstep(.02,.069,abs(length(side)-.68)))*(.86+.14*cos(t*3.));
        b=(1.-smoothstep(.02,.067,abs(length(side)-.57)))*(.86+.14*cos(t*3.));
        a=max(a,ring((side-vec2(.74,-.1))*vec2(1.,.76),.16));
    }else{
        float fold=p.x-.24*p.y;
        float streak=1.-smoothstep(.01,.06,abs(fold-.02*sin(t)));
        float line=1.-smoothstep(.01,.024,abs(fold+.085));
        a=streak*.82+line*.32;
        b=exp(-length(vec2(fold*5.,p.y-.26*sin(t)))*4.);
    }
    float fade=(1.-smoothstep(.92,.999,max(abs(p.x),abs(p.y))));
    float shimmer=.65+.32*smoothstep(.64,1.,cos(t*2.7+p.x*4.+p.y*2.));
    COLOR*=vec4(mix(ink.rgb,cold.rgb,b),min(1.,max(a,b))*shimmer*fade);
}
