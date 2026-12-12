shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D world : hint_screen_texture, repeat_disable, filter_nearest;
uniform float block_size : hint_range(1.0, 32.0, 1.0) = 1.0;

uniform int grade : hint_range(0,7) = 7;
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
    }
    COLOR = vec4(ink,1.0);
}
