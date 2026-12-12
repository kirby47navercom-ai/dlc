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
    if (clouds) {
        // Two independent drifts. Mask out rafters and rooftops in the painted backdrop.
        float clear = (1.0-smoothstep(.12,.70,UV.y)) * smoothstep(.04,.23,sky.b-sky.r+.035) * smoothstep(.38,.7,luma);
        vec2 screen = SCREEN_UV;
        float distant = texture(mist, screen*vec2(1.3,2.1)+vec2(scroll*.00007-TIME*.009,.0)).r;
        float close_noise = texture(mist, screen*vec2(2.2,3.7)+vec2(scroll*.00023+TIME*.017,.47)).r;
        sky = mix(sky, vec3(.99,.975,.95),clear*(.54*smoothstep(.47,.69,distant)+.30*smoothstep(.56,.75,close_noise)));
        if (archive) {
            vec2 wind = vec2(scroll*.00038+TIME*.029, .11);
            float silvery = texture(mist, screen*vec2(2.3,4.2) + wind).r;
            vec3 rim = vec3(.15,.13,.115) * smoothstep(.56,.71,silvery) *
                       (1.0-smoothstep(.18,.68,UV.y)) * smoothstep(.54,.85,luma);
            sky = reflect_on(sky,rim * glint);
        }
    }
    if (weather>.001) {
        // The painted sun stays in place. Cold clouds pass in front of its upper projection.
        vec2 p=SCREEN_UV;
        vec2 front=p*vec2(1.09,2.74)+vec2(scroll*.000145-TIME*.033,.18);
        float bank=texture(mist,front).r;
        float vapor=texture(mist,front*1.91+vec2(-TIME*.012,.7)).r;
        float shape=.66*bank+.34*vapor;
        float lid=1.-smoothstep(.11,.50,p.y);
        float cover=lid*weather*smoothstep(.24,.78,luma);
        float cloud=smoothstep(.36,.64,shape);
        float lining=smoothstep(.47,.54,shape)*(1.-smoothstep(.54,.58,shape));
        vec3 blue=mix(vec3(.28,.66,.87),vec3(.975,.989,1.),cloud);
        sky=mix(sky,blue,cover*(.38+.30*cloud));
        sky=reflect_on(sky,vec3(.22,.194,.08)*lining*cover*glint);
        float trail=sin((p.y+.024*bank+.012*sin(front.x*4.))*122.);
        float breakage=texture(mist,vec2(p.x*4.-TIME*.27,p.y*16.)).r;
        sky+=vec3(.08,.115,.14)*smoothstep(.976,1.,trail)*cover*smoothstep(.45,.70,breakage);
    }
    if (glass) {
        float stripe = abs(fract(UV.x + .15 * UV.y - TIME * .041) - .48);
        float pane = smoothstep(.68,.93,luma) * smoothstep(.13,.32,UV.y);
        vec3 band = vec3(1.0,.87,.58) * reflection * glint * pane *
            (1.0-smoothstep(.001,.022,stripe) + .36 * (1.-smoothstep(.015,.075,stripe)));
        sky = reflect_on(sky,band);
    }
    COLOR = vec4(sky,1.);
}
