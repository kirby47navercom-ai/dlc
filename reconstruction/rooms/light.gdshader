shader_type canvas_item;
render_mode unshaded;
#include "res://scenes/effects/precipitation.gdshaderinc"
uniform vec4 grade : source_color = vec4(1.0);
uniform vec4 lift : source_color = vec4(1.0, 0.75, 0.33, 1.0);
uniform float glimmer : hint_range(0.0, 0.35) = 0.11;
uniform float mist : hint_range(0.0, 0.1) = 0.01;
uniform float edge : hint_range(0.0, 0.4) = 0.14;
uniform float reflect_water : hint_range(0.0, 1.0) = 0.0;
uniform float rainfall : hint_range(0.0, 1.0) = 0.0;
uniform float raised : hint_range(0.0, 1.0) = 0.0;
uniform float room_time = 0.0;
uniform float defocus : hint_range(0.,1.) = 0.;
uniform bool opening = false;
uniform vec2 projector = vec2(1.,.7);
varying vec4 shade_color;
void vertex() {
    shade_color = COLOR;
}
float rain(vec2 uv,float rate) {
    vec2 q = vec2(uv.x+uv.y*.073,uv.y-room_time*rate);
    vec2 lanes = q*vec2(129.,6.);
    vec2 id = floor(lanes);
    float k = fract(sin(dot(id,vec2(37.13,101.74)))*1687.36);
    vec2 p = fract(lanes);
    float stem = 1.-smoothstep(.012,.067,abs(p.x-.14-.72*k));
    float drop = smoothstep(.18,.35,p.y)*(1.-smoothstep(.35,.37,p.y));
    return stem*drop*smoothstep(.38,1.,k);
}
void fragment() {
    vec2 q = UV;
    float r = smoothstep(0.82, 1.0, q.y);
    q.x += 0.00094 * r * reflect_water * sin(q.y * 174.0 + room_time * 1.7 + q.x * 3.0);
    vec4 base = texture(TEXTURE,q);
    // A short iris kernel on the painted background only. The two sets of hands stay sharp.
    if (defocus > .0) {
        vec2 s = TEXTURE_PIXEL_SIZE * defocus * 1.6;
        vec2 u = vec2(s.x,0.);
        vec2 v = vec2(.5*s.x,.866*s.y);
        vec2 w = vec2(.5*s.x,-.866*s.y);
        base = .25*base + .125*(texture(TEXTURE,q+u)+texture(TEXTURE,q-u)
            + texture(TEXTURE,q+v)+texture(TEXTURE,q-v)
            + texture(TEXTURE,q+w)+texture(TEXTURE,q-w));
    }
    float u = q.x + q.y * 0.165 + 0.011 * sin(room_time * 0.55);
    float shaft = max(0.0,sin(u*34.0)*0.44 + cos(u*21.0)*0.37 + cos(u*69.0)*0.18);
    float beam = shaft * shaft * (1.0 - q.y * 0.71);
    vec2 d = (SCREEN_UV - 0.5)*2.0;
    float shade = smoothstep(0.24, 1.72, dot(d,d));
    float low = smoothstep(0.43,0.91,q.y);
    vec3 tone = base.rgb * mix(grade.rgb,vec3(1.0),raised * .56);
    float gray = dot(tone,vec3(.25,.58,.17));
    tone = mix(tone,vec3(gray),low * 0.19);
    tone *= 1.0 - edge*shade - low*0.14;
    tone += lift.rgb * (beam * glimmer + mist + raised*.025);
    if (rainfall>0.001) {
        float veil = rain(q,.91)*.26+rain(q*1.56+vec2(.7,.4),.99)*.19;
        float puddle = smoothstep(.79,.905,q.y);
        float luster = smoothstep(.57,.91,sin(q.y*530.+room_time*3.+sin(q.x*50.))*cos(q.x*61.+room_time));
        tone += (veil*(1.-puddle)+.09*puddle*luster)*rainfall*vec3(.68,.86,1.);
    }
    COLOR = vec4(tone,base.a) * shade_color;
    if (opening) {
        float distance_to_edge = aperture_edge(SCREEN_UV,projector,shade_color.a);
        COLOR.a = base.a*(1.-smoothstep(-.125,.125,distance_to_edge));
    }
}
