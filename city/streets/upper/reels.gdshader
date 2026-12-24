shader_type canvas_item;
render_mode unshaded;

// The two hubs are printed into the station window atlas. Keep the brass rims
// still and expose only the moving spokes inside each bearing.
uniform vec3 reel_left = vec3(150.5, 210.5, 30.5);
uniform vec3 reel_right = vec3(209.5, 180.5, 31.0);
uniform float phase : hint_range(0.0, 6.284) = 0.0;
varying vec4 tint;

void vertex() {
    tint = COLOR;
}

void fragment() {
    vec2 point = UV / TEXTURE_PIXEL_SIZE;
    vec3 hub = distance(point, reel_left.xy) < reel_left.z ? reel_left : reel_right;
    vec2 spoke = point - hub.xy;
    float angle = phase * step(length(spoke), hub.z);
    vec2 rotated = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * spoke;
    vec4 paint = texture(TEXTURE, (hub.xy + rotated) * TEXTURE_PIXEL_SIZE);
    paint.a = smoothstep(0.34, 0.59, paint.a);
    COLOR = paint * tint;
}
