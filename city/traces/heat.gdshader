shader_type canvas_item;
render_mode unshaded;

uniform vec4 ember : source_color = vec4(1.0,.6,.18,1.0);
uniform vec4 steam : source_color = vec4(1.0,.955,.68,1.0);
uniform float breeze : hint_range(.0,.3) = .08;
uniform float speed : hint_range(.2,4.0) = 1.65;

void fragment() {
    float t=TIME*speed;
    float h=1.-UV.y;
    float flicker=sin(t+UV.x*5.+h*9.);
    float x=UV.x+breeze*flicker*h;
    float mask=smoothstep(.0,.24,h)*(1.-smoothstep(.53,1.,h))*smoothstep(.04,.32,min(x,1.-x));
    float w=sin(21.*x+1.1*sin(h*12.-t*.74)+.8*sin(h*7.-t*1.55));
    float glow=pow(max(0.,w),5.0)*mask;
    float core=glow*glow;
    float pin=pow(max(0.,sin(x*43.+h*6.+t*.8)),9.)*pow(max(.0,sin(h*19.-t*2.8+x*9.)),9.)*mask;
    vec3 ink=mix(ember.rgb,steam.rgb,min(1.,h+core+.6*pin));
    COLOR*=vec4(ink, .14*mask+glow*(.87-.49*h)+pin*.78);
}
