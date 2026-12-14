shader_type canvas_item;
render_mode unshaded;

// A pale layer of morning air behind the two sharp paper silhouettes.
uniform float distance_blur : hint_range(0.0, 2.0, 0.1) = 0.8;
uniform vec4 air : source_color = vec4(1.0, 0.95, 0.82, 0.18);

void fragment() {
    vec2 d = TEXTURE_PIXEL_SIZE * distance_blur;
    vec3 image = texture(TEXTURE, UV + d).rgb + texture(TEXTURE, UV - d).rgb;
    image += texture(TEXTURE, UV + vec2(d.x, -d.y)).rgb + texture(TEXTURE, UV - vec2(d.x, -d.y)).rgb;
    float amount = air.a * (0.65 + smoothstep(0.3, 0.9, UV.y));
    COLOR = vec4(mix(image * 0.25, air.rgb, amount), COLOR.a);
}
