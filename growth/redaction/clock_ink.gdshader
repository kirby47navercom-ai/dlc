shader_type canvas_item;
uniform float progress : hint_range(0.0, 1.0) = 0.12;

float fibre(vec2 p) {
    return fract(sin(dot(p, vec2(37.3, 71.1))) * 1234.5);
}

void fragment() {
    float fleck = fibre(floor(UV*vec2(430.0, 11.0)));
    float edge = 0.1 * sin(155.0*UV.x + 0.4*TIME) + 0.07*sin(78.0*UV.x + TIME);
    float core = 1.0 - smoothstep(0.26, 0.40, abs(UV.y-0.5) + edge + (fleck-0.5)*0.2);
    float wet = 1.0 - smoothstep(progress-0.02, progress+0.004, UV.x+0.005*fleck);
    COLOR = vec4(mix(vec3(0.50,0.32,0.20), COLOR.rgb, wet), core*(0.15+0.85*wet)*(0.84+0.16*fleck));
}
