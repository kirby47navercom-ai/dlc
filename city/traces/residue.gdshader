shader_type canvas_item;
render_mode unshaded;

// Mounted on the edge of the actual paper, joint or glass. No viewport copies.
uniform int tool : hint_enum("Heat", "Replay", "Wire") = 0;
uniform vec4 light : source_color = vec4(1.0, 0.74, 0.39, 0.68);
uniform vec4 shadow : source_color = vec4(0.50, 0.16, 0.03, 0.57);
uniform float offset : hint_range(0.0, 6.3) = 0.0;
varying vec4 tint;

void vertex() {
    tint = COLOR;
}

void fragment() {
    vec2 p = UV;
    float t = TIME + offset;
    vec4 ink;
    if (tool == 0) {
        float y = 1.0 - p.y;
        float drift = 0.15 * sin(y * 7.0 - t * 3.4) + 0.046 * sin(y * 14.0 - t * 4.0);
        float edge = p.x - 0.48 - drift * (0.22 + y);
        float steam = smoothstep(0.0, 0.16, y) * (1.0 - smoothstep(0.18, 1.0, y));
        float profile = 1.0 - smoothstep(0.03, 0.21, abs(edge));
        float shine = 0.61 + 0.34 * sin(14.0 * y - t * 4.6);
        ink = mix(shadow, light, smoothstep(-0.05, 0.06, edge));
        ink.a *= profile * steam * shine;
    } else if (tool == 1) {
        // Misregistered impressions shift a fraction of a line, then settle.
        float row = floor(p.y * 3.0);
        float beat = max(0.0, sin(t * 3.0 - row * 0.63));
        float x = p.x + 0.10 * beat - 0.03 * row;
        float band = 1.0 - smoothstep(0.15, 0.30, abs(fract(p.y * 3.0) - 0.5));
        float inside = smoothstep(0.09, 0.14, x) * (1.0 - smoothstep(0.8, 0.88, x));
        ink = mix(shadow, light, beat * beat);
        ink.a *= band * inside * (0.44 + 0.55 * beat);
    } else {
        vec2 cell = floor(p * vec2(5.0, 10.0));
        float link = step(abs(cell.x - 2.0), 0.49) * step(0.24, fract(p.y * 10.0));
        ink = mix(shadow, light, smoothstep(-0.25, 0.91, sin(1.2 * cell.y + 5.4 * t)));
        ink.a *= link * (1.0 - smoothstep(0.28, 0.5, abs(p.y - 0.5)));
    }
    COLOR = ink * tint;
}
