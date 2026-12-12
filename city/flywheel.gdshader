shader_type canvas_item;
render_mode unshaded;

uniform float rpm : hint_range(0.0, 120.0) = 22.0;
uniform vec2 hub = vec2(116.0, 589.0);
uniform vec2 radius = vec2(101.0, 111.0);

varying vec4 tint;
void vertex() {
    tint = COLOR;
}

void fragment() {
    // Preserve the elliptical projection of the wheel in the atlas.
    vec2 local = (UV / TEXTURE_PIXEL_SIZE - hub) / radius;
    float angle = -TIME * rpm * TAU / 60.0;
    float c = cos(angle);
    float s = sin(angle);
    mat2 wheel = mat2(vec2(c,s), vec2(-s,c));
    float inside = 1.0 - smoothstep(0.965, 1.0, length(local));
    vec2 sample_at = mix(UV, (hub + radius * (wheel * local)) * TEXTURE_PIXEL_SIZE, inside);
    vec4 ink = texture(TEXTURE, sample_at);
    ink.a = smoothstep(0.34,0.59,ink.a);
    COLOR = tint * ink;
}
