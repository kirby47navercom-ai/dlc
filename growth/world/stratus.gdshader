shader_type canvas_item;
render_mode unshaded;

uniform sampler2D mist : repeat_enable, filter_linear;
uniform float scroll;
uniform bool open_sky = false;

void fragment() {
    vec2 uv = UV * vec2(1.10, .86);
    float haze = texture(mist, uv + vec2(scroll*.00012-TIME*.012,.51)).r;
    float whorl = texture(mist, uv*2.1 + vec2(scroll*.00022-TIME*.022,.24)).r;
    float field = .63*haze + .37*whorl - .32*UV.y;
    float air = smoothstep(.412,.54,field);
    float edge = 1.0-smoothstep(.0,.92,UV.y);
    vec3 sky = mix(vec3(.77,.88,1.),vec3(1.,.984,.91),smoothstep(.48,.57,field));
    COLOR = vec4(sky, air*edge*(open_sky ? .77 : .24));
}
