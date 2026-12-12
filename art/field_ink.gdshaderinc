// Keep the same warm line colour and soft highlights in the original and restored game.
vec3 field_palette(vec3 rgb) {
    float value = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
    float ink = 1.0 - smoothstep(0.07, 0.32, value);
    vec3 contour = vec3(0.105, 0.050, 0.063) + value * vec3(0.55, 0.46, 0.53);
    vec3 pigment = mix(vec3(value), rgb, 1.04);
    return mix(pigment, contour, ink * 0.58);
}
