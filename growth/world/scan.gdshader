shader_type canvas_item;
render_mode unshaded;

// Read the field after its display filter and before the dialogue and workshop.
uniform sampler2D paper : hint_screen_texture, repeat_disable, filter_nearest;
uniform float phase : hint_range(0., 1.) = 0.0;
uniform int tier : hint_range(0, 2) = 0;
uniform vec2 focus = vec2(0.5, 0.5);
uniform float previous_block = 1.0;
uniform int previous_grade = 7;
uniform float previous_rate = 0.0;
uniform vec4 brass : source_color = vec4(1., .74, .34, 1.);

float flecks(vec2 uv, float edge) {
    vec2 grid = uv * vec2(23., 13.);
    vec2 cell = floor(grid);
    vec2 noise = fract(sin(vec2(dot(cell, vec2(7.2,71.)), dot(cell.yx, vec2(31.3,5.35)))) * 2861.4);
    vec2 p = abs(fract(grid) - .14 - noise * .72);
    return (1.0 - smoothstep(.0, .012, p.x*p.y + p.x*p.x*.09 + p.y*p.y*.06)) *
           (1.0 - smoothstep(.0, .11, abs(edge - .05 + noise.x*.12)));
}

float rim(float edge) {
    return .87 * exp(-abs(edge)*490.) + .25 * exp(-abs(edge)*49.);
}

// Simulate the outgoing palette and sampling grid on the live scene only.
// No screenshot of the workshop or saved copy of a previous district.
vec3 old_print(vec2 uv, vec2 pixel) {
    vec2 cell = pixel * previous_block;
    vec3 ink = textureLod(paper, (floor(uv/cell) + .5) * cell, 0.).rgb;
    if (previous_grade == 0) {
        float y = dot(ink, vec3(.27, .63, .1));
        ink = vec3(y < .28 ? .14 : floor(y * 10. + .5) / 10.);
    } else if (previous_grade < 3) {
        float steps = previous_grade == 1 ? 4. : 12.;
        ink = floor(ink * steps + .5) / steps;
    }
    return ink;
}

void fragment() {
    float life = sin(phase * PI);
    float bands = smoothstep(.75, .95, fract(FRAGCOORD.y / 5.));
    float edge;
    float light;
    if (tier == 2) {
        edge = UV.x - (phase * 1.08 - .04);
        float outgoing = smoothstep(-.001, .001, edge);
        vec3 ink = old_print(SCREEN_UV, SCREEN_PIXEL_SIZE);
        if (previous_rate > 0.) {
            // Step just the faint shutter shadow at the old frame rate.
            float exposure = floor(phase * previous_rate * .6) / (previous_rate * .6);
            float stripe = fract(UV.y - exposure);
            ink *= 1. - .075 * bands - .055 * exp(-stripe * 10.);
        }
        light = (rim(edge * 1.5) + flecks(UV, edge) * .82) * life;
        COLOR = vec4(mix(ink, brass.rgb + .19, clamp(light, 0., 1.)), max(outgoing, light));
    } else {
        if (tier == 1) {
            vec2 offset = (UV - focus) / SCREEN_PIXEL_SIZE;
            float radius = length(offset) * SCREEN_PIXEL_SIZE.y;
            float t = 1. - pow(1. - phase, 2.);
            edge = radius - (.06 + t * 1.1);
            light = rim(edge) + .68 * rim(edge + .126);
        } else {
            edge = UV.y - (phase * 1.16 - .08);
            light = rim(edge) + .06 * bands * exp(-abs(edge)*9.);
        }
        float sparkle = flecks(UV, edge);
        COLOR = vec4(brass.rgb + .24 * sparkle + .12 * light, (.74 * light + .95 * sparkle) * life);
    }
}
