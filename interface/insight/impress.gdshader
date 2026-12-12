shader_type canvas_item;
render_mode unshaded;

// The two original ink plates share a press clock, but have separate contact times.
uniform sampler2D lettering : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 pigment : source_color = vec4(0.055, 0.104, 0.175, 1.0);
uniform float face_width : hint_range(150.0,280.0) = 219.0;
uniform float strike : hint_range(0.0,0.36) = 0.21;
uniform float grain : hint_range(0.0,0.25) = 0.06;

group_uniforms Playback;
uniform float age : hint_range(-0.12,1.0) = 0.16;
uniform float richness : hint_range(0.0,1.0) = 1.0;
uniform float slope = 0.144;
uniform float half_band = 140.0;
uniform float phase = 0.57;
uniform float opacity = 1.0;
uniform bool paper = false;
uniform bool detail = true;
varying vec2 canvas;

void vertex() {
    canvas = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}

float fleck(vec2 p) {
    vec3 seed = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
    seed += dot(seed, seed.yzx + 19.19);
    return fract((seed.x + seed.y)*seed.z);
}

void fragment() {
    float x = canvas.x/1600.0;
    float half_width = half_band;
    if (!paper) {
        float enter = smoothstep(0.0,0.148,phase - 0.054*x);
        float leave = smoothstep(0.806,0.964,phase - 0.036*x);
        half_width *= enter-leave;
    }
    float inside = half_width - abs(canvas.y - 450.0 + (canvas.x - 800.0)*slope);
    if (inside < 1.0) { discard; }
    vec2 q = (UV - 0.5) * 288.0;
    float up = paper ? 0.0 : clamp(-age / 0.057, 0.0, 1.0);
    float drop = paper ? 0.0 : step(0.0,age)*(1.0-smoothstep(0.0,0.03,age));
    q.y += 11.0*up - 2.3*drop;
    vec2 uv = q / (face_width*(1.0 + strike*up - 0.025*drop)) + 0.5;
    float mark = texture(lettering,uv).a;
    float fiber = fleck(floor(canvas*0.93));
    if (detail) {
        // Short fibrous edge while the plate meets the paper, without a halo.
        float wet = paper ? 0.0 : 1.0 - smoothstep(0.0,0.042,age);
        float pressure = (0.45 + 1.7*wet) / face_width;
        vec2 offset = vec2(fiber - 0.5, fleck(floor(canvas.yx))-0.5);
        mark = max(mark,texture(lettering,uv+offset*pressure).a);
    }
    float contact = paper ? 1.0 : smoothstep(-0.051,-0.004,age);
    float black = dot(pigment.rgb,vec3(0.299,0.587,0.114));
    vec3 colour = mix(vec3(black),pigment.rgb,richness);
    if (detail) {
        colour += grain * (fiber-0.38);
    }
    COLOR = vec4(colour,mark * contact * opacity * smoothstep(1.0,4.0,inside));
}
