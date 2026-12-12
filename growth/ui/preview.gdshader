shader_type canvas_item;
render_mode unshaded;

// 그림의 비율은 유지하고 작업대에서 같은 곳의 현재 해상도와 복원 해상도를 비교한다.
uniform float current = 1.0;
uniform float target = 1.0;
uniform vec2 window_size = vec2(484.0, 211.0);

void fragment() {
    float cell = max(1.0, UV.x < 0.5 ? current : target);
    vec2 scale = window_size * TEXTURE_PIXEL_SIZE;
    vec2 sampled = (floor(UV * window_size / cell) + vec2(0.5)) * cell / window_size;
    vec2 uv = (sampled - 0.5) * scale / max(scale.x, scale.y) + 0.5;
    // 채색이 종이 끝으로 갈수록 불규칙하게 옅어진다.
    vec2 d = min(UV, 1.0 - UV) * window_size;
    vec2 p = UV * window_size;
    float brush = sin(p.x * 0.11 + p.y * 0.23) * 2.2 + sin(p.x * 0.29 - p.y * 0.33) * 1.5;
    brush += fract(sin(dot(floor(p), vec2(12.19, 59.27))) * 4523.63) * 3.5;
    float wash = smoothstep(0.0, 13.0, min(d.x, d.y) + brush - 3.0);
    COLOR = vec4(texture(TEXTURE, uv).rgb, COLOR.a * wash);
}
