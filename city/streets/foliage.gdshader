shader_type canvas_item;
render_mode unshaded;

uniform bool breeze = true;
uniform float period : hint_range(1.5, 6.0) = 3.2;
uniform float leaf_travel : hint_range(0.0, 12.0) = 7.5;
uniform float cutoff : hint_range(0.0, 0.95) = 0.921;
uniform float edge : hint_range(0.01, 0.35) = 0.063;

varying vec4 tint;
varying vec2 local;
varying float gust;

void vertex() {
    tint = COLOR;
    local = VERTEX;
    // Each planter catches the same breeze a little later along the street.
    gust = TIME * TAU / period - MODEL_MATRIX[3].x * 0.005;
}

void fragment() {
    vec2 uv = UV;
    if (breeze) {
        float tip = smoothstep(8.0, 164.0, -local.y);
        float border = 1.0 - smoothstep(184.0, 207.0, abs(local.x));
        float drift = 0.74 * sin(gust + local.y * 0.006) + 0.26 * sin(2.0 * gust + local.x * 0.022);
        uv.x += TEXTURE_PIXEL_SIZE.x * leaf_travel * tip * border * drift;
    }
    vec4 tex = texture(TEXTURE, uv);
    tex.a = smoothstep(cutoff, cutoff + edge, tex.a);
    COLOR = tex * tint;
}
