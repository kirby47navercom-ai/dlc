shader_type canvas_item;
render_mode unshaded;

// 황동의 반사광은 조작판의 어두운 글씨 영역을 건드리지 않는다.
uniform vec3 metal : source_color = vec3(1.0, 0.78, 0.45);
uniform vec3 plate : source_color = vec3(0.17, 0.21, 0.23);
uniform float patina : hint_range(0, 1) = 0.05;
uniform float polish : hint_range(0, 1) = 0.8;

void fragment() {
    vec4 img = texture(TEXTURE, UV);
    float luma = dot(img.rgb, vec3(0.26, 0.60, 0.14));
    float brass = smoothstep(0.065, 0.26, img.r - img.b);
    vec3 aged_metal = mix(img.rgb, metal * (luma * 1.38), 0.48);
    vec3 painted = mix(img.rgb, plate * (luma * 4.98), 0.68);
    vec3 result = mix(painted, aged_metal, brass);
    float beam = (UV.x + UV.y * 0.19) - (fract(TIME * 0.12) * 2.2 - 0.5);
    float sheen = pow(max(1.0 - abs(beam) * 9.0, 0.0), 2.0);
    result += sheen * brass * polish * vec3(0.25,0.19,0.11);
    COLOR = vec4(mix(result, vec3(luma), patina), img.a) * COLOR.a;
}
