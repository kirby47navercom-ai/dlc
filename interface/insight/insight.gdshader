shader_type canvas_item;
render_mode unshaded;

// Coordinates in the 1600 × 900 layout, also when the window is letterboxed.
uniform sampler2D eyes : source_color, filter_linear, repeat_disable;
uniform sampler2D profile : source_color, filter_linear, repeat_disable;
uniform vec2 profile_center = vec2(515.0, 234.0);
uniform float profile_scale : hint_range(0.5, 3.0) = 1.62;
uniform vec2 eye_anchor = vec2(632.0, 226.0);
uniform vec2 focus = vec2(726.0, 459.0);
uniform float enlargement : hint_range(1.0, 2.0) = 1.21;
uniform float slope : hint_range(-0.24, 0.24) = 0.144;
uniform float half_band : hint_range(60, 172) = 140.0;
uniform vec4 paper : source_color = vec4(1.0, 0.98, 0.934, 1.0);
uniform vec4 ink : source_color = vec4(0.014, 0.032, 0.063, 1.0);
uniform vec4 blue : source_color = vec4(0.008, 0.287, 0.66, 1.0);
uniform vec4 cyan : source_color = vec4(0.21, 0.932, 1.0, 1.0);

group_uniforms Playback;
uniform float phase : hint_range(0.0, 1.0) = 0.54;
uniform int frame : hint_range(0, 23) = 14;
uniform float pixel : hint_range(1.0, 11.0) = 1.0;
uniform float saturation : hint_range(0.0, 1.0) = 1.0;
uniform bool streaks = true;
uniform bool still = false;

float grain(float v) {
    return fract(52.982 * fract(v * 0.06711 + 0.00584));
}

float in_cell(vec2 st) {
    return step(0.0, min(st.x, st.y)) * step(max(st.x, st.y), 1.0);
}

vec3 lines(vec2 p, float clock) {
    float x = p.x + 0.062*p.y;
    float stripe = grain(floor(x / 14.0));
    float wire = grain(floor(x / 4.0));
    float lift = fract((p.y + 2700.0*clock) / 670.0 + wire);
    float edge = smoothstep(0.64, 0.96, lift);
    float value = 0.18 + 0.33*stripe + 0.18*wire + 0.19*sin(x*0.017) + 0.29*edge;
    vec3 sky = mix(blue.rgb * 0.68, cyan.rgb, value);
    return mix(sky, paper.rgb, smoothstep(0.82, 1.0, wire) * (0.23 + 0.68*edge));
}

void fragment() {
    vec2 p = UV * vec2(1600.0, 900.0);
    vec2 xy = (floor(p / pixel) + 0.5)*pixel;
    float x = UV.x;
    // The paper cutout slips into light one beat before the eyelids open.
    float open = still ? 1.0 : smoothstep(0.045, 0.235, phase - 0.055*x);
    float shut = still ? 0.0 : smoothstep(0.775, 0.942, phase - 0.046*x);
    float width = max(0.0, open - shut);
    float fade = smoothstep(0.0, 0.099, phase) * (1.0 - smoothstep(0.87, 1.0, phase));
    vec2 portrait = (xy - vec2(800.0, 450.0)) / profile_scale + profile_center;
    vec2 st = portrait / vec2(textureSize(profile, 0));
    float mask = texture(profile, st).a * in_cell(st);
    float light = smoothstep(0.25, 0.55, mask);
    float cut = smoothstep(0.62, 0.76, mask);
    vec3 field = mix(ink.rgb, mix(blue.rgb, paper.rgb, 0.39), light * 0.43);
    field = mix(field, paper.rgb, cut * (0.77 + 0.23*open));
    float skew = p.y - 450.0 + (p.x - 800.0)*slope;
    float d = abs(skew) - width*half_band;
    if (d < 11.0) {
        // Clamp inside the active 1152 × 448 tile even at fractional zoom.
        vec2 cell = vec2(textureSize(eyes, 0)) / vec2(3.0, 8.0);
        vec2 uv = ((xy - focus)/enlargement + eye_anchor) / cell;
        vec2 origin = vec2(float(frame % 3), float(frame / 3));
        vec2 inset = vec2(0.5) / cell;
        vec2 sample_uv = (origin + clamp(uv, inset, 1.0-inset)) / vec2(3.0, 8.0);
        vec4 drawing = texture(eyes, sample_uv);
        vec3 background = streaks ? lines(xy, phase) : mix(blue.rgb, cyan.rgb, 0.27);
        vec3 shot = mix(background, drawing.rgb, drawing.a * in_cell(uv));
        float sweep = still ? 0.0 : (1.0 - smoothstep(0.0, 0.083, abs(x - phase*2.35 + 0.11)));
        vec3 border = mix(ink.rgb, paper.rgb, 0.98*smoothstep(4.8,6.0,d));
        border = mix(border, ink.rgb, smoothstep(7.6,8.8,d));
        if (streaks) {
            border = mix(border, cyan.rgb, sweep*0.86);
        }
        shot = mix(shot, border, smoothstep(-0.8, 0.7, d));
        field = mix(field, shot, (1.0 - smoothstep(9.0, 10.5, d))*smoothstep(0.0,0.045,width));
    }
    vec3 print_color = dot(field, vec3(0.299, 0.587, 0.114))*paper.rgb;
    COLOR = vec4(mix(print_color, field, saturation), fade);
}
