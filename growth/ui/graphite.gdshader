shader_type canvas_item;
render_mode unshaded;

// 글자, 우표 수, 버튼 테두리는 원래 픽셀 밀도로 선명하게 남긴다.
void fragment() {
    float light = dot(COLOR.rgb, vec3(0.26, 0.62, 0.12));
    COLOR = vec4(vec3(light), COLOR.a);
}
