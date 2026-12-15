shader_type canvas_item;
render_mode unshaded;
#include "res://scenes/effects/negative.gdshaderinc"
#include "res://scenes/effects/precipitation.gdshaderinc"

uniform int shot : hint_range(0,2) = 0;
uniform float develop : hint_range(0.0,1.0) = 1.0;
uniform float screen : hint_range(0.0,1.0) = 1.0;
uniform bool selvage = false;
uniform bool overlay = false;
uniform float flare : hint_range(0.0,1.0) = 0.0;
uniform vec2 chosen = vec2(0.5,0.5);
uniform vec4 street = vec4(0.08,0.342,0.08,0.71);
uniform float patina : hint_range(0.,1.) = .74;
uniform float rain_gain : hint_range(0.,1.) = .90;
uniform bool reduced = false;
uniform bool gentle = false;
uniform float reel_time = 0.;

float speck(vec2 p) {
    return fract(51.967*fract(dot(p,vec2(.06711,.005837))));
}
void fragment() {
    vec2 pos = UV*3.;
    vec2 q = fract(pos);
    vec2 cell = floor(pos);
    float tooth = speck(floor(q*vec2(1600.,900.)));
    float grade = 1.;
    float seam = 0.;
    if (shot == 1) {
        float sweep = q.x - q.y*.14 - .044*speck(floor(q*vec2(49.,40.)));
        if (selvage) {
            float rule = abs(q.x-q.y*.14-(-.225+screen*1.44));
            float hatch = step(.91,fract(q.y*36.0));
            seam = (1.-smoothstep(.0008,.0027+hatch*.008,rule)) * .86;
        }
        grade = 1.-smoothstep(-.30 + screen*1.44,-.19 + screen*1.44,sweep);
    }
    float pitch = 1.+9.*(1.-grade);
    vec2 film = vec2(1280.,720.);
    vec2 uv = grade>.992 ? q : ((floor(q*film/pitch)+.5)*pitch/film);
    float seconds = reduced ? 0. : reel_time;
    float wind = reduced ? 0. : 1.-develop;
    if (!reduced) uv += gate_weave(q,seconds,wind)*patina/film;
    uv = clamp(uv,.5/film,1.-.5/film);
    vec3 c = texture(TEXTURE, (cell+uv)/3.).rgb;
    float grey = dot(c,vec3(.29,.58,.13));
    c = mix(vec3(.13,.20,.26)*.64+vec3(.63,.67,.73)*grey,c,grade);
    if (shot==1 && overlay) {
        vec3 raw = texture(TEXTURE, (cell+clamp(q,.5/film,1.-.5/film))/3.).rgb;
        c = mix(c,raw,.48*(1.-grade));
    }
    c = mix(c,vec3(1.,.87,.54),seam);
    if (shot == 0 && q.x > street.x && q.x < street.y && q.y > street.z && q.y < street.w) {
        // Only the street beyond the door is in the rain. The parcel stays readable.
        float away = smoothstep(street.x,street.x+.035,q.x)*(1.-smoothstep(street.y-.025,street.y,q.x));
        float sill = 1.-smoothstep(street.w-.18,street.w,q.y);
        float rain = streaks(q,seconds,1.73)*.45 + streaks(q+vec2(.6,.26),seconds,.98)*.82;
        vec3 wet = c*vec3(.73,.91,1.)+vec3(.03,.083,.177)*(1.-c);
        wet += (1.-wet)*vec3(.63,.82,1.)*rain;
        c = mix(c,wet,away*sill*rain_gain);
    }
    c = develop_memory(c,q,seconds,wind,patina*(reduced ? .32 : 1.),1.);
    vec2 d = (q-.5)*vec2(1.32,1.);
    c *= 1.-.28*smoothstep(.37,.84,length(d));
    // The top edge is part of the projector hood, with the title printed on it.
    float hood = .86*(1.-smoothstep(.018,.175,q.y));
    c = mix(c,vec3(.032,.075,.102),hood);
    c += (tooth-.5)*.022;
    float radius=length((q-chosen)*vec2(1.78,1.));
    float sweep = abs(radius-.58*flare);
    float response = sin(flare*PI)*(gentle ? .23 : 1.);
    if (!reduced) c += vec3(.56,.32,.105)*(1.-smoothstep(.0,.032,sweep))*response;
    c += vec3(.12,.09,.05)*(1.-smoothstep(0.,.42,radius))*response;
    // The image travels through the gate without sliding the drawing.
    float edge = length((q-.5)*vec2(1.3,1.));
    float reveal = 1.-smoothstep(-.16+develop*1.05,develop*1.05,edge);
    COLOR = vec4(mix(vec3(.035,.095,.118),c,reveal),1.);
}
