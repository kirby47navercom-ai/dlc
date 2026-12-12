shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D world : hint_screen_texture, repeat_disable, filter_nearest;
uniform float block_size : hint_range(1.0, 32.0, 1.0) = 1.0;

uniform int grade : hint_range(0,7) = 7;
// Keep the filter opt-in: the raw pixel grid and UI must stay untouched.
uniform bool daylight = false;
uniform vec4 sky_tint : source_color = vec4(1.0, 0.855, 0.605, 1.0);
uniform vec4 shade_tint : source_color = vec4(0.30, 0.46, 0.66, 1.0);

vec3 halation(vec2 uv) {
    vec3 c = textureLod(world, uv, 0.0).rgb;
    return c * smoothstep(0.75, 0.99, dot(c, vec3(0.26, 0.64, 0.10)));
}

vec3 lens(vec3 ink, vec2 uv, vec2 cell) {
    // A cool falloff around the warm focal area of the painted street.
    vec2 centre = (uv - vec2(0.50, 0.56)) * vec2(1.30, 1.05);
    float edge = smoothstep(0.12, 0.77, dot(centre, centre));
    ink *= mix(vec3(1.0), shade_tint.rgb, edge * 0.36);
    if (grade >= 4) {
        // Broken skylight between the roof trusses, fading before the walking lane.
        float x = (uv.x + 0.48 * uv.y - 0.80) / (1.0 + uv.y * 0.65);
        float beam = 1.0 - smoothstep(0.0, 0.22, abs(x));
        beam += 0.63 * (1.0 - smoothstep(0.0, 0.027, abs(x - 0.09)));
        beam += 0.51 * (1.0 - smoothstep(0.0, 0.058, abs(x + 0.23)));
        float strength = (1.0 - smoothstep(0.0, 0.84, uv.y)) * beam;
        ink += sky_tint.rgb * (1.0 - ink) * strength * 0.22;
    }
    if (grade >= 7) {
        // Only neighboring highlights spill light. Preserve the dark outline of SD faces.
        vec2 d = cell * 2.5;
        vec3 glow = halation(uv + d) + halation(uv - d)
                  + halation(uv + vec2(d.x, -d.y)) + halation(uv - vec2(d.x, -d.y));
        ink += (1.0 - ink) * sky_tint.rgb * glow * 0.042;
    }
    return ink;
}

void fragment() {
    vec2 cell = SCREEN_PIXEL_SIZE * max(1.0, round(block_size));
    vec2 sample_at = (floor(SCREEN_UV / cell) + 0.5) * cell;
    vec3 ink = textureLod(world, sample_at, 0.0).rgb;
    if (grade == 0) {
        float y = dot(ink, vec3(0.27,0.63,0.10));
        // The prototype backdrop is gray. Colored sprite pixels collapse to charcoal shapes.
        float chroma = max(ink.r, max(ink.g,ink.b)) - min(ink.r,min(ink.g,ink.b));
        float tone = chroma > 0.025 ? 0.14 : floor(y*10.0+0.5)/10.0;
        ink = vec3(tone);
    } else if (grade == 1) {
        ink = floor(ink*4.0+0.5)/4.0;
    } else if (grade == 2) {
        ink = floor(ink*12.0+0.5)/12.0;
    } else if (daylight) {
        ink = lens(ink, sample_at, cell);
    }
    COLOR = vec4(ink,1.0);
}
