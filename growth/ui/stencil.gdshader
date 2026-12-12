shader_type canvas_item;
render_mode unshaded;

uniform float steps : hint_range(1.0, 64.0, 1.0) = 28.0;
uniform bool color_print = false;

varying float opacity;
void vertex() {
    opacity = COLOR.a;
}

void fragment() {
    vec2 pitch = TEXTURE_PIXEL_SIZE * steps;
    vec2 point = (floor(UV / pitch) + vec2(0.5)) * pitch;
    vec4 sample_ink = texture(TEXTURE, point);
    float tone = dot(sample_ink.rgb, vec3(0.26, 0.62, 0.12));
    vec3 dye = color_print ? sample_ink.rgb : vec3(0.31 + floor(tone * 3.0) * 0.22);
    COLOR = vec4(dye, step(0.82, sample_ink.a) * opacity);
}
