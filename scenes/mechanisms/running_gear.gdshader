shader_type canvas_item;
render_mode unshaded;

// ComfyUI에서 찍은 36칸의 차륜과 연결봉. 차체와 명판은 원본 해상도를 보존한다.
uniform sampler2D running_gear : source_color, repeat_disable, filter_linear;
uniform float artwork_width = 2172.0;
uniform float roll_distance : hint_range(0.15, 1.0, 0.01) = 0.59;
uniform float wash : hint_range(0.0, 1.0) = 0.0;
varying vec2 tile;
varying vec4 tint;

void vertex() {
    tint = COLOR;
    // 열차 한 대의 너비를 단위로 삼는다. 카메라 이동과 프레임 속도에 영향을 받지 않는다.
    float span = length(MODEL_MATRIX[0].xy) * artwork_width;
    float path = MODEL_MATRIX[3].x * sign(MODEL_MATRIX[0].x);
    float pose = floor(fract(path / max(1.0, span * roll_distance)) * 36.0);
    tile = vec2(mod(pose, 4.0), floor(pose * 0.25));
}

void fragment() {
    vec4 ink = texture(TEXTURE, UV);
    // 촬영 카드 1216×448, 원화 배율 0.54. 보일러의 아랫단에서 두 그림을 잇는다.
    vec2 card = vec2(608.0, 224.0) + (UV - 0.5) * vec2(2172.0, 724.0) * 0.54;
    vec2 at = (card - vec2(16.0, 258.0)) / vec2(1184.0, 154.0);
    if (at.y >= 0.0 && at.y <= 1.0) {
        vec2 cell = clamp(at, vec2(0.0006,0.0041), vec2(0.9994,0.9959));
        vec4 wheel = texture(running_gear, (tile + cell) / vec2(4.0, 9.0));
        float amount = smoothstep(0.008, 0.077, at.y);
        ink = mix(ink, wheel, amount);
    }
    ink.a = smoothstep(0.34, 0.59, ink.a);
    ink.rgb = mix(ink.rgb, mix(vec3(0.21,0.15,0.12), vec3(1.0,0.98,0.89), ink.rgb), wash);
    COLOR = ink * tint;
}
