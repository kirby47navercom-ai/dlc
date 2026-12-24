shader_type canvas_item;
render_mode unshaded;

// The cast iron belongs to the middle distance. Paint in the local haze
// without letting the sky or the buildings behind bleed through the piers.
uniform float air : hint_range(0.0, 1.0) = 0.59;
uniform float contrast : hint_range(0.0, 1.0) = 0.75;
varying vec4 atmosphere;

void vertex() {
    atmosphere = COLOR;
}

void fragment() {
    vec4 paint = texture(TEXTURE, UV);
    float coverage = smoothstep(0.34, 0.59, paint.a);
    vec3 iron = mix(vec3(0.38, 0.39, 0.41), paint.rgb, contrast);
    COLOR = vec4(mix(iron, atmosphere.rgb, air), coverage * atmosphere.a);
}
