shader_type canvas_item;
render_mode unshaded;

uniform bool print = true;
uniform float glint : hint_range(0.0,1.0) = 1.0;
uniform bool glass = true;
uniform bool archive = false;
uniform bool clouds = true;
uniform float scroll;
uniform float weather : hint_range(0.,1.) = 0.0;
uniform sampler2D mist : repeat_enable, filter_linear;
uniform float reflection : hint_range(0.0, 1.0) = .43;

group_uniforms SkyAfterTheLastSeal;
uniform float overcast : hint_range(0.0, 1.0) = 0.0;
uniform float aperture : hint_range(0.0, 1.0) = 0.0;
uniform float projector_off : hint_range(0.0, 1.0) = 0.0;
// Center of the painted lens on the tower panorama, in the source UVs.
uniform vec2 dome = vec2(.542, .111);
uniform float break_at = .76;
uniform bool still_clouds = false;
group_uniforms;

// Spend only the remaining light in each channel, retaining the lines on bright glass.
vec3 reflect_on(vec3 base, vec3 light) {
    vec3 room = max(vec3(0.),1.-base);
    return base + light * room / (room + light + .0001);
}

void fragment() {
    vec3 sky = texture(TEXTURE, UV).rgb;
    float luma = dot(sky, vec3(.2126,.7152,.0722));
    if (!print) {
        sky = mix(vec3(luma),sky,.37)*.66 + vec3(.24,.23,.20);
    } else if (!glass) {
        sky = mix(sky,vec3(.84,.82,.79),.15);
    }
    float sky_time = still_clouds ? 0.0 : TIME;
    if (clouds) {
        // Two independent drifts. Mask out rafters and rooftops in the painted backdrop.
        float clear = (1.0-smoothstep(.12,.70,UV.y)) * smoothstep(.04,.23,sky.b-sky.r+.035) * smoothstep(.38,.7,luma);
        vec2 screen = SCREEN_UV;
        float distant = texture(mist, screen*vec2(1.3,2.1)+vec2(scroll*.00007-sky_time *.009,.0)).r;
        float close_noise = texture(mist, screen*vec2(2.2,3.7)+vec2(scroll*.00023+sky_time *.017,.47)).r;
        sky = mix(sky, vec3(.99,.975,.95),clear*(.54*smoothstep(.47,.69,distant)+.30*smoothstep(.56,.75,close_noise)));
        if (archive) {
            vec2 wind = vec2(scroll*.00038+sky_time *.029, .11);
            float silvery = texture(mist, screen*vec2(2.3,4.2) + wind).r;
            vec3 rim = vec3(.15,.13,.115) * smoothstep(.56,.71,silvery) *
                       (1.0-smoothstep(.18,.68,UV.y)) * smoothstep(.54,.85,luma);
            sky = reflect_on(sky,rim * glint);
        }
    }
    if (weather>.001 && overcast<.999) {
        // The painted sun stays in place. Cold clouds pass in front of its upper projection.
        vec2 p=SCREEN_UV;
        vec2 front=p*vec2(1.09,2.74)+vec2(scroll*.000145-sky_time *.033,.18);
        float bank=texture(mist,front).r;
        float vapor=texture(mist,front*1.91+vec2(-sky_time *.012,.7)).r;
        float shape=.66*bank+.34*vapor;
        float lid=1.-smoothstep(.11,.50,p.y);
        float cover=lid*weather*(1.0-overcast)*smoothstep(.24,.78,luma);
        float cloud=smoothstep(.36,.64,shape);
        float lining=smoothstep(.47,.54,shape)*(1.-smoothstep(.54,.58,shape));
        vec3 blue=mix(vec3(.28,.66,.87),vec3(.975,.989,1.),cloud);
        sky=mix(sky,blue,cover*(.38+.30*cloud));
        sky=reflect_on(sky,vec3(.22,.194,.08)*lining*cover*glint);
        float trail=sin((p.y+.024*bank+.012*sin(front.x*4.))*122.);
        float breakage=texture(mist,vec2(p.x*4.-sky_time *.27,p.y*16.)).r;
        sky+=vec3(.08,.115,.14)*smoothstep(.976,1.,trail)*cover*smoothstep(.45,.70,breakage);
    }
    if (glass) {
        float stripe = abs(fract(UV.x + .15 * UV.y -sky_time * .041) - .48);
        float pane = smoothstep(.68,.93,luma) * smoothstep(.13,.32,UV.y);
        vec3 band = vec3(1.0,.87,.58) * reflection * glint * pane *
            (1.0-smoothstep(.001,.022,stripe) + .36 * (1.-smoothstep(.015,.075,stripe)));
        sky = reflect_on(sky,band);
    }
    if (projector_off > .001) {
        // Follow the armillary sphere when the camera pans. Pull the projected
        // light out of the paper without losing the dark arcs of its brass cage.
        vec2 sphere = (UV - dome) * vec2(TEXTURE_PIXEL_SIZE.y / TEXTURE_PIXEL_SIZE.x, 1.);
        float ring = length(sphere);
        float corona = 1.0 - smoothstep(.09, .45, ring);
        float lamp = 1.0 - smoothstep(.056, .094, ring);
        float blown = smoothstep(.68, .99, luma);
        vec3 iron = mix(sky, vec3(luma) * vec3(.75,.78,.88), .58);
        iron *= 1. - .42 * blown;
        vec3 lens = vec3(.22,.286,.348) * (.6 + .6 * luma + .16 * sphere.y);
        sky = mix(sky, mix(iron, lens, lamp * blown), projector_off * corona);
    }
    if (overcast > .001) {
        vec2 uv = UV * vec2(3.6, 2.7) + vec2(-.006 * sky_time, .17);
        float depth = texture(mist, uv).r * .62 + texture(mist, uv * vec2(2.08,2.2) + vec2(-.01*sky_time, .37)).r * .38;
        float light = dot(sky, vec3(.26,.64,.1));
        // Overcast light falls on the roofs as well as the blue gaps. Luma
        // keeps the line work on the railings, domes and glass intact.
        float cool = max(smoothstep(.57, .94, light), smoothstep(.06, .37, sky.b - sky.r));
        float sky_mask = cool * (1.0 - smoothstep(.08,.58,UV.y));
        vec3 dusk = mix(sky, light * vec3(.87, .90, 1.02), .54) * vec3(.73,.76,.87);
        vec3 bank = mix(vec3(.33,.37,.51), vec3(.74,.76,.83), smoothstep(.31,.66,depth));
        vec3 clouds_in_ink = mix(dusk,bank, .69 * sky_mask);
        float rift = (SCREEN_UV.x - break_at) * 2.5 + .06 * (depth - .5);
        float edge = 1.0 - smoothstep(.015,.36,abs(rift));
        float silver = 1.0 - smoothstep(.07,.59,SCREEN_UV.y);
        clouds_in_ink = reflect_on(clouds_in_ink,vec3(1.,.896,.68) * edge * silver * aperture * (.38 + sky_mask));
        sky = mix(sky, clouds_in_ink, overcast);
    }
    COLOR = vec4(sky,1.);
}
