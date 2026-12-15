shader_type canvas_item;
render_mode unshaded;

uniform vec4 sunshine : source_color = vec4(1.0, 0.89, 0.59, 0.34);
uniform vec2 focus = vec2(0.67, -0.55);
uniform float shaft_time = 0.;
uniform float strength_scale : hint_range(0.,1.) = 1.;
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
    COLOR = vec4(sunshine.rgb, sunshine.a * strength * strength_scale) * tint;
}
