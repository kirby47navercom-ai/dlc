shader_type canvas_item;
render_mode unshaded;

// 종이 바탕에 인쇄된 작은 삽화의 그림자를 담갈색 잉크로 바꾼다.
uniform float pigment : hint_range(0.0, 1.0) = 0.64;
uniform float grain : hint_range(0.0, 0.12) = 0.045;
varying vec4 tint;

void vertex() {
    tint = COLOR;
}

void fragment() {
    vec4 base = texture(TEXTURE, UV);
    vec2 offset = TEXTURE_PIXEL_SIZE * 1.7;
    vec3 soft = (texture(TEXTURE, UV + offset).rgb + texture(TEXTURE, UV - offset).rgb
        + texture(TEXTURE, UV + vec2(offset.x, -offset.y)).rgb
        + texture(TEXTURE, UV + vec2(-offset.x, offset.y)).rgb) * 0.25;
    vec3 print_color = mix(base.rgb, soft, 0.35);
    vec3 ink = vec3(0.21, 0.15, 0.12);
    vec3 paper = vec3(1.0, 0.98, 0.89);
    vec3 wash = mix(ink, paper, print_color);
    float tooth = fract(52.982 * fract(dot(UV / TEXTURE_PIXEL_SIZE, vec2(0.0671, 0.00584))));
    wash += (tooth - 0.5) * grain;
    COLOR = vec4(mix(base.rgb, wash, pigment), smoothstep(0.33, 0.62, base.a)) * tint;
}
