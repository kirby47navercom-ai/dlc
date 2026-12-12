shader_type canvas_item;
render_mode unshaded;

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 0.88, 0.46);

void fragment() {
    // 한 번만 대각선으로 지나는 황동 반사광. 인장 밖의 투명한 여백은 그대로 둔다.
    float along = dot(UV, vec2(0.76, 0.24));
    float x = abs(along - mix(-0.23, 1.23, progress));
    float flash = 1.0 - smoothstep(0.0, 0.19, x);
    COLOR.rgb = mix(COLOR.rgb, tint, flash * 0.85);
}
