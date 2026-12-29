shader_type canvas_item;
render_mode unshaded;

// The reel has 352 px cells. Eleven texels divide each cell exactly.
void fragment() {
    vec2 cell = TEXTURE_PIXEL_SIZE * 11.0;
    vec2 sample_uv = (floor(UV / cell) + 0.5) * cell;
    vec4 press = texture(TEXTURE, sample_uv);
    float luma = dot(press.rgb, vec3(0.30, 0.59, 0.11));
    vec3 print = mix(vec3(0.06, 0.19, 0.23), vec3(0.85, 0.97, 0.86), floor(0.5 + luma * 5.0) / 5.0);
    COLOR = vec4(print, smoothstep(0.29, 0.54, press.a));
}
