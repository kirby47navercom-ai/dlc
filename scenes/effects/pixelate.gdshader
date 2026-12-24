shader_type canvas_item;
render_mode unshaded, blend_disabled;

#include "res://scenes/effects/ink_palette.gdshaderinc"

uniform sampler2D world : hint_screen_texture, repeat_disable, filter_nearest;
uniform float block_size : hint_range(1.0, 32.0, 1.0) = 1.0;

// Only the memory canal drives this ring. Leave other fields at their native grid.
uniform float memory_radius = -1.0;
uniform vec2 memory_origin = vec2(0.5);
uniform float previous_grid = 1.0;

uniform int grade : hint_range(0,7) = 7;
// Keep the filter opt-in: the raw pixel grid and UI must stay untouched.
uniform bool daylight = false;
uniform float glint : hint_range(0.0,1.0) = 1.0;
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
        ink += sky_tint.rgb * (1.0 - ink) * strength * 0.22 * mix(0.86,1.0,glint);
    }
    if (grade >= 7) {
        // Only neighboring highlights spill light. Preserve the dark outline of SD faces.
        vec2 d = cell * 2.5;
        vec3 glow = halation(uv + d) + halation(uv - d)
                  + halation(uv + vec2(d.x, -d.y)) + halation(uv - vec2(d.x, -d.y));
        ink += (1.0 - ink) * sky_tint.rgb * glow * (0.042 * glint);
    }
    return ink;
}

void fragment() {
    float grid = block_size;
    float rim = 0.0;
    if (memory_radius >= 0.0) {
        vec2 offset = SCREEN_UV - memory_origin;
        offset.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
        float edge = length(offset) - memory_radius;
        grid = edge < 0.0 ? block_size : previous_grid;
        rim = (1.0 - smoothstep(0.0, 0.016, abs(edge))) * smoothstep(0.0, 0.05, memory_radius);
    }
    // A missing graphics level covers the same area of a 4K street.
    // The last level samples every physical pixel, including fine outlines.
    float density = max(1.0, 1.0 / (900.0 * SCREEN_PIXEL_SIZE.y));
    vec2 cell = SCREEN_PIXEL_SIZE * (grid > 1.0 ? round(round(grid) * density) : 1.0);
    vec2 sample_at = (floor(SCREEN_UV / cell) + 0.5) * cell;
    vec3 ink = textureLod(world, sample_at, 0.0).rgb;
    ink = print_palette(ink,grade);
    if (daylight && grade >= 3) {
        ink = lens(ink, sample_at, max(cell, SCREEN_PIXEL_SIZE * density));
    }
    vec3 light = block_size > previous_grid ? vec3(0.28, 0.91, 1.0) : sky_tint.rgb;
    COLOR = vec4(ink + (1.0 - ink) * light * rim * 0.4, 1.0);
}
