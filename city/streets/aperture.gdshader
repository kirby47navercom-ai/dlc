shader_type canvas_item;
render_mode unshaded;

// The moving glass comes from the same film as the editor. Its frame and feet stay there.
uniform vec2 film_grid = vec2(6.0, 5.0);
uniform vec2 centre = vec2(0.5, 0.303);
uniform float aperture : hint_range(0.04, 0.22) = 0.135;

void fragment() {
    float r = length(fract(UV * film_grid) - centre);
    COLOR.a *= 1.0 - smoothstep(aperture - 0.01, aperture, r);
}
