shader_type canvas_item;
render_mode unshaded;

// One sheet of cotton paper. All distances are in the 1600 × 900 canvas.
uniform sampler2D eyes : source_color, filter_linear, repeat_disable;
uniform vec2 eye_anchor = vec2(632.0, 226.0);
uniform vec2 focus = vec2(626.0, 473.0);
uniform vec2 glint_anchor = vec2(30.0, -3.0);
uniform float enlargement : hint_range(1.0, 2.0) = 1.21;
uniform float slope : hint_range(-0.24, 0.24) = 0.144;
uniform float half_band : hint_range(60, 172) = 140.0;
uniform vec4 paper : source_color = vec4(0.986, 0.963, 0.913, 1.0);
uniform vec4 ink : source_color = vec4(0.065, 0.106, 0.17, 1.0);
uniform vec4 thread : source_color = vec4(0.73, 0.157, 0.111, 1.0);
uniform vec2 stitch = vec2(291.0, 1309.0);
uniform vec2 feather = vec2(294.0, 438.0);
uniform float screen_pitch : hint_range(3.0, 12.0) = 5.25;

group_uniforms Playback;
uniform float phase : hint_range(0.0, 1.0) = 0.57;
uniform int frame : hint_range(0, 23) = 14;
uniform float pixel : hint_range(1.0, 11.0) = 1.0;
uniform float saturation : hint_range(0.0, 1.0) = 1.0;
uniform bool detail = true;
uniform bool still = false;
uniform vec2 beats = vec2(0.37, 0.16);

float tooth(vec2 p) {
    return fract(52.982 * fract(dot(floor(p), vec2(0.06711, 0.00584))));
}

float line(float d, float radius) {
    return 1.0 - smoothstep(radius - 0.61, radius + 0.61, abs(d));
}

// The red investigation thread travels between the impressions and pulls taut.
float bind(vec2 p, float depth) {
    float run = smoothstep(0.0, max(beats.x - beats.y, 0.08), beats.x);
    float tip = mix(stitch.x, stitch.y, run);
    float x = clamp((p.x - stitch.x) / max(1.0, tip - stitch.x), 0.0, 1.0);
    float slack = sin(PI*x) * (1.0 - smoothstep(-0.09, 0.0, beats.y));
    float cord = line(depth - 8.0 + 4.6*slack, 0.99);
    cord *= smoothstep(stitch.x-1.0, stitch.x+1.0, p.x) * (1.0 - smoothstep(tip-1.0, tip+1.0, p.x));
    vec2 tip_distance = vec2(min(abs(p.x - stitch.x), abs(p.x - tip)), depth - 8.0);
    float knot = 1.0 - smoothstep(3.2, 4.2, length(tip_distance));
    return max(cord,knot) * step(0.0, beats.x);
}

void fragment() {
    vec2 p = UV * vec2(1600.0, 900.0);
    float distance = p.y - 450.0 + (p.x - 800.0)*slope;
    float enter = still ? 1.0 : smoothstep(0.0, 0.148, phase - 0.054*UV.x);
    float leave = still ? 0.0 : smoothstep(0.806, 0.964, phase - 0.036*UV.x);
    float aperture = enter - leave;
    float d = abs(distance) - aperture*half_band;
    if (d >= 5.0 || aperture <= 0.0) { discard; }

    float fibre = tooth(p) - 0.5;
    vec3 sheet = paper.rgb + 0.033*fibre;
    vec2 xy = (floor(p / pixel) + 0.5)*pixel;
    vec2 cell = vec2(textureSize(eyes, 0)) / vec2(3.0, 8.0);
    vec2 drift = still ? vec2(0.0) : vec2(-5.0, 0.72)*(phase - 0.50);
    vec2 uv = ((xy - focus - drift)/enlargement + eye_anchor) / cell;
    vec2 origin = vec2(float(frame % 3), float(frame / 3));
    vec2 inset = vec2(0.5) / cell;
    vec4 drawing = texture(eyes, (origin + clamp(uv, inset, 1.0-inset)) / vec2(3.0, 8.0));
    vec3 shot = mix(sheet,drawing.rgb,drawing.a);

    // Print the outer locks of hair as a fading screen. The eyes remain untouched.
    float end = abs(xy.x - 800.0 + distance*0.205);
    float blank = smoothstep(feather.x, feather.y, end);
    if (detail && end > feather.x && end < feather.y) {
        vec2 plate = vec2(xy.x + xy.y, xy.y - xy.x) * 0.7071 / screen_pitch;
        float radius = length(fract(plate) - 0.5);
        float cover = mix(0.81,-0.08,blank);
        float dot_ink = 1.0 - smoothstep(cover-0.1,cover+0.1,radius);
        float value = dot(shot, vec3(0.299,0.587,0.114));
        shot = mix(shot, mix(ink.rgb,sheet,value*0.78), blank);
        blank = mix(blank,1.0 - dot_ink,0.90);
    }
    shot = mix(shot,sheet,blank);
    if (detail && !still) {
        if (beats.y >= 0.0 && beats.y < 0.128) {
            vec2 spot = abs(p - focus - drift - glint_anchor);
            float flash = smoothstep(0.0,0.017,beats.y)*(1.0-smoothstep(0.022,0.128,beats.y));
            float point = length(spot) - 3.1;
            float key = min(length(spot*vec2(0.106,1.0)), length(spot*vec2(1.0,0.23)));
            shot = mix(shot,vec3(1.0),flash*(1.0-smoothstep(0.2,1.6,min(point,key))));
        }
        if (distance > 0.0 && d > -20.0) {
            float depth = -d;
            float held = 1.0-smoothstep(0.779,0.83,phase);
            float seam = bind(p,depth);
            float margin = 1.0 - smoothstep(0.5,3.7,abs(depth-8.0));
            shot = mix(shot,sheet,0.84*margin*held*seam);
            shot = mix(shot,thread.rgb,seam*held);
        }
    }

    // One unprinted edge and one thin ink cut. No full-frame dimmer.
    shot = mix(shot,sheet,smoothstep(-1.0,0.3,d));
    shot = mix(shot,ink.rgb,smoothstep(1.8,3.0,d));
    float edge = (1.0-smoothstep(4.15,5.0,d))*smoothstep(0.0,0.04,aperture);
    vec3 print_color = vec3(dot(shot,vec3(0.299,0.587,0.114)));
    COLOR = vec4(mix(print_color,shot,saturation),edge);
}
