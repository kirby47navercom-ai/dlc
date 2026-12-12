shader_type canvas_item;
render_mode unshaded;

uniform int chain : hint_range(1, 3) = 1;
uniform vec4 copper : source_color = vec4(.98, .72, .32, 1.);
uniform vec4 gold : source_color = vec4(1., .91, .52, 1.);

float band(float d, float w) {
    return 1. - smoothstep(w - .55, w + .55, abs(d));
}

void fragment() {
    vec2 p = (UV - .5) * 176.;
    float r = length(p);
    float angle = atan(p.y, p.x) / TAU;
    float spin = TIME * (.017 + .012 * float(chain));
    float tooth = abs(fract((angle - spin)*12.) - .5);
    float teeth = band(r - 66., 3.) * (1. - smoothstep(.075, .11, tooth));
    float line = band(r - 63., 1.05);
    float alpha = max(teeth, line) * (.36 + float(chain)*.116);
    float sparkle = 0.;
    if (chain >= 2) {
        float point = abs(fract((angle + spin * 2.) * 2.) - .5) * 210.;
        float streak = fract((angle + spin * 2.) * 2. - .5);
        sparkle = band(abs(r-70.) + point, 3.8);
        sparkle += .75 * band(r - 70., 1.2) * exp(-streak * 20.);
        alpha += (.49 * exp(-abs(r-70.)*.29)) * exp(-point*.14);
    }
    if (chain == 3) {
        float tick = abs(fract((angle + spin * .45)*8.) - .5);
        alpha += .85 * band(r - 75., .87) + .95 * band(abs(r - 75.) + tick*57., 3.6);
        alpha += .16 * exp(-abs(r - 72.) * .19);
    }
    vec3 ink = mix(copper.rgb, gold.rgb, chain == 3 ? .75 : .15);
    COLOR = vec4(ink + sparkle * .32, clamp(alpha + sparkle, 0., 1.)) * COLOR;
}
