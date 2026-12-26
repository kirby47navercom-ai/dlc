shader_type canvas_item;
render_mode unshaded;

// Sample the round, lobed core of the foundry die in the shared city atlas.
// An impression reverses the face. The rim and the metal block stay on the die.
uniform bool tracing = false;
uniform vec2 centre_px = vec2(210.0, 607.0);
uniform float radius_px : hint_range(62.0, 88.0) = 82.5;
uniform vec4 vermilion : source_color = vec4(0.72, 0.10, 0.06, 1.0);

void fragment() {
    float edge = distance(UV / TEXTURE_PIXEL_SIZE, centre_px);
    float mask = 1.0 - smoothstep(radius_px - 1.8, radius_px, edge);
    vec4 dye = mix(COLOR, vec4(vermilion.rgb, COLOR.a), 0.28);
    if (tracing) {
        dye.rgb = mix(vec3(0.01, 0.13, 0.24), vec3(0.30, 0.96, 1.0), smoothstep(0.27, 0.87, COLOR.r));
    }
    COLOR = vec4(dye.rgb, dye.a * mask);
}
