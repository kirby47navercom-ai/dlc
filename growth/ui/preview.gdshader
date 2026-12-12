shader_type canvas_item;
render_mode unshaded;

// 작업대 사진 안에서만 월드의 현재 도트와 다음 단계의 도트를 나란히 보여 준다.
uniform float current = 1.0;
uniform float target = 1.0;
uniform vec2 window_size = vec2(534.0, 164.0);

void fragment() {
    float cell = max(1.0, UV.x < 0.5 ? current : target);
    vec2 uv = (floor(UV * window_size / cell) + vec2(0.5)) * cell / window_size;
    float ratio = window_size.y * TEXTURE_PIXEL_SIZE.y / (window_size.x * TEXTURE_PIXEL_SIZE.x);
    uv.y = (uv.y - 0.5) * ratio + 0.5;
    COLOR = texture(TEXTURE, uv) * COLOR.a;
}
