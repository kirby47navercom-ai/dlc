shader_type canvas_item;
render_mode unshaded;

uniform vec4 sunshine : source_color = vec4(1.0, 0.89, 0.59, 0.34);
uniform vec2 focus = vec2(0.67, -0.55);
uniform float shaft_time = 0.;
uniform float strength_scale : hint_range(0.,1.) = 1.;
uniform float overcast : hint_range(0.,1.) = 0.;
uniform float aperture : hint_range(0.,1.) = 0.;
uniform float break_at = .76;
uniform float reaches = .46;
varying vec4 tint;
void vertex() {
    tint = COLOR;
}

void fragment() {
    vec2 ray = UV - focus;
    float a = atan(ray.x * 1.778, ray.y);
    float t = shaft_time * 0.17;
    float beams = 0.37 + 0.19 * sin(23.0 * a + t) + 0.16 * sin(9.0 * a - t)
                       + 0.11 * sin(51.0 * a - 1.3 * t) + 0.08 * sin(113.0 * a + t);
    float strength = clamp(beams, 0.0, 1.0) * (1.0 - 0.93 * UV.y);
    float light = sunshine.a * strength * strength_scale * (1.0 - overcast);
    float shade = .245 * overcast;
    if (aperture > .001) {
        // A single opening. The narrow core and its penumbra share a point
        // above the glass and diverge towards the hand on the platform.
        float center = mix(break_at, reaches, UV.y / .715);
        float width = .014 + .09 * UV.y;
        float x = (UV.x - center) / width;
        float veil = 1.0 - smoothstep(.35, 2.36, abs(x));
        float core = 1.0 - smoothstep(.09, .91, abs(x));
        float seed = .72 + .14 * sin(x*9. + .4*t) + .14 * sin(x*22.-.55*t);
        float band = (.21*veil + core * seed) * (1.0 - smoothstep(.33,.96,UV.y));
        shade *= 1. - aperture * veil;
        light += aperture * strength_scale * .6 * band;
    }
    float coverage = light + shade * (1.0-light);
    vec3 color = mix(vec3(.17,.207,.32), sunshine.rgb, light/max(.00001,coverage));
    COLOR = vec4(color,coverage) * tint;
}
