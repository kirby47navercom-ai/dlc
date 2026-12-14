shader_type canvas_item;
render_mode unshaded;

// Sample a tiny print of the street using the saved film, not the live run.
uniform float block : hint_range(1.0, 11.0, 1.0) = 1.0;
uniform float color_ink : hint_range(0.0, 1.0) = 1.0;

void fragment() {
    vec2 uv = UV;
    if (block > 1.0) {
        vec2 cell = max(fwidth(UV), TEXTURE_PIXEL_SIZE) * (1.0 + (block - 1.0) * 0.60);
        uv = (floor(uv / cell) + 0.5) * cell;
    }
    vec3 paint = texture(TEXTURE, uv).rgb;
    vec3 ink = vec3(0.10, 0.18, 0.20);
    float light = dot(paint, vec3(0.26, 0.62, 0.12));
    vec3 gray = mix(ink, vec3(0.95, 0.90, 0.80), light);
    COLOR = vec4(mix(gray, paint, color_ink), COLOR.a);
}
