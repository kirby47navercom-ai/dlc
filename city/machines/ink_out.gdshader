shader_type canvas_item;
render_mode unshaded;

uniform sampler2D painted : hint_screen_texture, filter_linear, repeat_disable;
uniform float radius : hint_range(-0.2, 1.6) = -0.2;
uniform vec2 origin = vec2(0.75, 0.48);

void fragment() {
    vec3 art = texture(painted, SCREEN_UV).rgb;
    vec2 p = (UV - origin) * vec2(1.777778, 1.0);
    float r = length(p);
    float dark = smoothstep(radius, radius + 0.12, r);
    float grey = dot(art, vec3(0.299, 0.587, 0.114));
    COLOR = vec4(mix(art, vec3(grey), dark), 1.0);
}
