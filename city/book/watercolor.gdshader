shader_type canvas_item;

// 지면의 명암과 글자색은 유지하고 삽화에 물감이 차오른다.
uniform float pigment : hint_range(0.0, 1.0) = 1.0;

void fragment() {
    vec3 paint = COLOR.rgb;
    float gray = dot(paint, vec3(0.299, 0.587, 0.114));
    float stroke = smoothstep(0.13, 0.9, gray);
    vec3 sketch = mix(vec3(0.19, 0.15, 0.12), vec3(1.0, 0.972, 0.908), stroke);
    COLOR.rgb = mix(sketch, paint, pigment);
}
