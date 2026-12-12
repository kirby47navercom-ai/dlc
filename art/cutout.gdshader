shader_type canvas_item;
render_mode unshaded;

uniform float cutoff : hint_range(0.0, 0.95) = 0.34;
uniform bool painted = true;
uniform float edge : hint_range(0.01, 0.35) = 0.25;

varying vec4 tint;
void vertex(){
    tint = COLOR;
}

void fragment(){
    vec4 tex = texture(TEXTURE, UV);
    tex.a = smoothstep(cutoff, cutoff + edge, tex.a);
    if (!painted) {
        tex.rgb = vec3(dot(tex.rgb, vec3(0.26, 0.62, 0.12)));
    }
    COLOR = tex * tint;
}
