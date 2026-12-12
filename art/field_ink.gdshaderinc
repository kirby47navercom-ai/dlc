// Keep the same warm line colour and soft highlights in the original and restored game.
vec3 field_palette(vec3 rgb) {
    float value = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
    float ink = 1.0 - smoothstep(0.07, 0.32, value);
    vec3 contour = vec3(0.105, 0.050, 0.063) + value * vec3(0.55, 0.46, 0.53);
    vec3 pigment = mix(vec3(value), rgb, 1.04);
    return mix(pigment, contour, ink * 0.58);
}

// Thin exterior matte, measured in field pixels. Field sprites have their
// horizontal pivot inside the drawing. Sprite2D.flip_h reverses the quad's
// local x coordinates but retains the four source UV corners.
uniform float outline_px : hint_range(0.0, 2.0, 0.05) = 0.95;
varying vec2 ink_step;

vec2 pad_ink(inout vec2 point, inout vec2 uv, int id, vec2 texel, float scale_px) {
    float radius = outline_px / max(scale_px, 0.0001);
    vec2 corner = vec2(id >= 2 ? 1.0 : -1.0, (id == 1 || id == 2) ? 1.0 : -1.0);
    point += vec2(sign(point.x), corner.y) * radius;
    uv += corner * texel * radius;
    return texel * radius;
}

float inside_frame(vec2 uv, vec4 rect) {
    vec2 p = uv - rect.xy;
    return float(all(greaterThanEqual(p, vec2(0.0))) && all(lessThan(p, abs(rect.zw))));
}
