shader_type canvas_item;
render_mode unshaded, blend_disabled;

#include "res://scenes/effects/negative.gdshaderinc"
#include "res://scenes/effects/precipitation.gdshaderinc"

// The copy is taken after the restored pixel grid, before the dialogue and the print.
uniform sampler2D photographed : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D proof : source_color, repeat_disable, filter_linear_mipmap;
uniform bool preview = false;
uniform vec2 proof_size = vec2(1.);
uniform float clock = 0.;
uniform float sensitivity : hint_range(0.,1.) = 1.;
uniform float softness : hint_range(0.,1.) = 0.;
group_uniforms Sun;
uniform vec2 source = vec2(.72,.08);
uniform vec4 warmth : source_color = vec4(1.,.853,.584,1.);
uniform float light : hint_range(0.,1.) = .78;
uniform float daylight : hint_range(0.,1.) = 0.;
uniform float lean = .4;
uniform float glass : hint_range(0.,1.) = 0.;
uniform float heat : hint_range(0.,1.) = 0.;
uniform float water : hint_range(0.,1.) = 0.;
group_uniforms Archive;
uniform float wet : hint_range(0.,1.) = 0.;
uniform float ground : hint_range(0.,1.) = .906;
uniform float puddles : hint_range(0.,1.) = .41;
uniform bool opening = false;
uniform vec2 projector = vec2(1.,.7);
uniform float print_weight : hint_range(0.,1.) = 0.;
uniform float leader : hint_range(0.,1.) = 0.;
uniform float reel_time = 0.;
uniform float perforation : hint_range(0.,1.) = 0.;
uniform float playback : hint_range(0.,1.) = 0.;
group_uniforms Lens;
uniform vec2 focus = vec2(.52,.73);
uniform float pull : hint_range(0.,1.) = 0.;
uniform float contact : hint_range(0.,1.) = 0.;
uniform float reflected : hint_range(0.,1.) = 0.;
uniform float bloom : hint_range(0.,1.) = .51;
uniform float cast : hint_range(0.,1.) = .81;
uniform float droplets : hint_range(0.,1.) = .8;
uniform float halide : hint_range(0.,1.) = .86;
group_uniforms;

float density(vec3 c) {
    return dot(c,vec3(.25,.65,.1));
}

vec3 photograph(vec2 uv, float level) {
    if (preview) return textureLod(proof,(uv-.5)*proof_size+.5,level).rgb;
    return textureLod(photographed,uv,level).rgb;
}

// Out-of-focus six-blade highlights along the optical axis.
float iris(vec2 pos,float scale) {
    vec2 m = abs(pos)/scale;
    float d = max(m.y, dot(m,vec2(.86603,.5)));
    return (1.-smoothstep(.72,1.18,d))*.38+.47*(1.-smoothstep(.0,.19,abs(d-.86)));
}

vec3 sunlight(vec3 ink,vec2 uv,vec2 origin,vec3 blurred) {
    vec2 lens = vec2(1.778,1.);
    vec2 p = (uv-origin)*lens;
    // The wheels of the artificial sky cast a fixed pattern. Clouds break it after the reveal.
    float a = (p.x+lean*p.y)/(1.+max(p.y,-.24)*.84);
    float shade = .5+.24*sin(uv.x*7.+uv.y*.52+clock*.38)+.26*cos(uv.x*13.+clock*.49);
    float cloud_gap = mix(1.,.34+.92*smoothstep(.14,.84,shade),daylight);
    float gate = a + daylight*sin(clock*.32+uv.x*6.)*.042;
    float sash = .61+.19*cos(gate*43.)+.20*cos(gate*93.+.76);
    float silks = 1.-smoothstep(.03,.39,abs(gate));
    float beam = silks*(.22+.78*sash*sash)*(1.-smoothstep(.06,.93,uv.y));
    float white = smoothstep(.44,.97,density(blurred));
    float d = dot(p,p);
    float glare = .62/(1.+d*36.)+.098/(.11+d*4.7);
    glare += (1.-smoothstep(.0,.011,abs(p.y+.028*p.x)))*.18/(1.+p.x*p.x*9.);
    // Reflections are brightest on the upper panes. Preserve the ink around eyes and lettering.
    float horizon = 1.-smoothstep(.27,.80,uv.y);
    float mask = (.45+.55*white)*horizon;
    float strength = light*cloud_gap*sensitivity;
    float lit = cast*(mask*(glare*.91+beam*.68)+.13*beam);
    vec2 axis = (.5-origin)*lens;
    float ghost = iris(p-axis*1.23,.047)+iris(p-axis*1.39,.021)+.53*iris(p-axis*1.63,.093);
    vec3 glass_flare = vec3(.64,.81,1.)*ghost*.14+warmth.rgb*iris(p-axis*.57,.026)*.13;
    float haze = (white*.21+.10*horizon)*light*cloud_gap;
    vec3 shine = warmth.rgb*(lit*strength+haze*sensitivity)+glass_flare*strength;
    if (glass>.0) {
        float prism = .5+.5*sin(gate*38.+.27*sin(clock*.34));
        shine += vec3(.53,1.,.78)*glass*mask*prism*prism*.122*strength;
    }
    float headroom = 1.-.45*smoothstep(.68,.93,density(blurred));
    return ink + (1.-ink)*(1.-exp(-shine*headroom));
}

void fragment() {
    vec2 pixel = preview ? 1./vec2(1600.,900.) : SCREEN_PIXEL_SIZE * max(1.,1./(900.*SCREEN_PIXEL_SIZE.y));
    vec2 aspect = vec2(pixel.y/pixel.x,1.);
    vec2 uv = preview ? UV : SCREEN_UV;
    vec2 focal = (uv-focus)*aspect;
    float distance_to_subject = length(focal);
    float edge = smoothstep(.23,.76,length((uv-vec2(.5,.58))*vec2(1.35,1.)));
    vec2 sample_at = uv;
    float film = print_weight*halide;
    if (film > .0) {
        sample_at += pixel*gate_weave(uv,reel_time,leader)*film;
    }
    float top = 1.-smoothstep(.12,.63,uv.y);
    if (heat > .0) {
        float shimmer = sin(uv.y*104.+clock*3.4+2.*sin(uv.x*19.+clock))+.67*sin(uv.y*153.+uv.x*17.-clock*3.);
        sample_at.x += pixel.x*1.18*shimmer*top*heat;
    }
    float falling = wet;
    float burn = 0.;
    if (opening) {
        float rim = aperture_edge(uv,projector,wet);
        falling = 1.-smoothstep(-.125,.125,rim);
        burn = .43*(1.-smoothstep(.0,.047,abs(rim)))+.31*(1.-smoothstep(.0,.15,abs(rim)));
    }
    vec4 bead = vec4(0.);
    if (falling > .0) {
        float pane = smoothstep(.34,.69,length((uv-vec2(.5,.56))*vec2(1.46,1.)));
        bead = (wet_glass(uv,clock,6.8)+wet_glass(uv+vec2(.387,.081),clock,13.3)*.51)*falling*droplets*pane;
        sample_at += (bead.xy*9.1 + vec2(bead.w*2.,0.))*pixel;
    }
    float defocus = softness*2.45+pull*2.94*smoothstep(.168,.58,distance_to_subject);
    vec3 ink = photograph(sample_at,defocus);
    if (playback>.0) {
        // The colour channels go slightly out of register on the moving edge of the old tape.
        // Keep the recorded body, the hands and the parcel on the sharp central track.
        float outer = edge * smoothstep(.19,.42,distance_to_subject);
        float roll = tracking(uv,reel_time);
        vec2 offset = vec2((1.57+3.46*roll)*outer*playback*pixel.x,0.);
        vec2 shift = vec2(photograph(sample_at+offset,defocus).r,photograph(sample_at-offset,defocus).b);
        ink.rb = mix(ink.rb,shift,.61);
        float head_switch = smoothstep(.956,.993,uv.y);
        float noise = emulsion_hash(floor(uv*vec2(376.,690.))+floor(reel_time*16.))-.5;
        ink += (1.-ink)*vec3(.29,.94,1.)*playback*exp(-distance_to_subject*7.4)*.21;
        ink += (outer*roll*.105+head_switch*.155)*noise*playback;
    }
    if (light>0. || water>0. || heat>0.) {
        vec3 scatter = photograph(sample_at,4.);
        float intensity = smoothstep(.5,.94,density(scatter))*min(1.,light+water+heat);
        vec3 hot = scatter*smoothstep(.47,.94,density(scatter));
        float headroom = 1.-.62*smoothstep(.65,.94,density(scatter));
        ink += (1.-ink)*hot*bloom*headroom*sensitivity*(.28+.53*top);
        if (light>0.) ink = sunlight(ink,uv,source,scatter);
        if (heat>0.) {
            float fire = .54+.12*cos(uv.y*9.+clock*.64);
            ink += (1.-ink)*vec3(.88,.33,.064)*top*heat*(.19+intensity*fire)*sensitivity;
        }
        if (water>0.) {
            vec2 w = uv*vec2(19.,13.);
            w.x += sin(w.y*1.74+clock*1.23)+.41*cos(w.x+clock);
            w.y += cos(w.x+clock*.68)+.37*sin(w.x*1.23-clock);
            float ripple = (1.-smoothstep(.0,.51,abs(sin(w.x)+cos(w.y))));
            float falloff = top*.64 + smoothstep(.78,.98,uv.y)*.49;
            ink += (1.-ink)*vec3(.27,.91,1.)*water*falloff*sensitivity*(.12+.28*ripple)*(.48+.52*intensity);
        }
    }
    if (falling > .0) {
        float rain = streaks(uv,clock,1.9)*.30+streaks(uv+vec2(.61,.27),clock,.83)*.58;
        float curb = wet_ground(uv,clock);
        float visible = .29+.71*edge;
        // Paving reflects the actor in the captured world. Marks printed above this layer never reflect.
        if (uv.y > ground) {
            float drop = uv.y-ground;
            float depth = smoothstep(.0,.12,drop);
            vec2 r = uv*vec2(57.,685.);
            float waves = sin(r.y+sin(r.x+clock*.54)+clock*3.1)+.6*sin(r.y*2.3+r.x-clock*4.);
            vec2 mirror = vec2(uv.x,ground-drop*1.56)+vec2(waves,cos(r.y*1.3+clock))*pixel*(1.+6.*depth);
            vec3 pool = photograph(mirror,1.32+depth*1.85);
            float coat = smoothstep(.0,.009,drop)*puddles*falling*(.78+.14*waves)*(1.-.61*depth);
            ink = mix(ink,pool*vec3(.91,.95,1.),coat);
        }
        ink = mix(ink,ink*vec3(.81,.937,1.)+vec3(.018,.048,.102)*(1.-ink),falling);
        ink += (1.-ink)*vec3(.68,.87,1.)*falling*(rain*(1.-smoothstep(.8,.97,uv.y))*visible+.39*curb);
        ink += vec3(.72,.88,1.)*bead.z*.94+vec3(.12,.17,.18)*bead.w;
    }
    if (film>0.) ink = develop_memory(ink,uv,reel_time,leader,film,perforation);
    ink += (1.-ink)*vec3(1.,.683,.292)*burn*sensitivity*(.68+.32*edge);
    if (contact>0.) {
        vec2 local = focal*vec2(1.,1.12);
        float streak = exp(-abs(local.y+.14*local.x)*470.-abs(local.x)*18.);
        float cut = exp(-abs(local.x-.14*local.y)*560.-abs(local.y)*51.);
        float shine = exp(-length(local)*32.);
        ink += (1.-ink)*vec3(1.,.82,.39)*contact*sensitivity*(.68*shine+.97*streak+.68*cut);
    }
    if (reflected>0.) {
        float falloff = exp(-distance_to_subject*6.);
        ink += (1.-ink)*vec3(1.,.73,.32)*falloff*.42*reflected*sensitivity;
    }
    COLOR = vec4(ink,1.);
}
