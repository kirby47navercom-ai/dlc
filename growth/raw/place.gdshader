shader_type canvas_item;
render_mode unshaded;

// Only a small crop of the existing panorama and quay. This layer stays
// beneath the actual props and the cast, even when the detective crosses it.
uniform sampler2D vista : source_color, filter_linear, repeat_disable;
uniform sampler2D quay : source_color, filter_linear, repeat_disable;
uniform vec4 sky_region;
uniform vec4 deck_region;
uniform float weight = 0.0;
uniform bool painted = false;

void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    float mask = 1.0-smoothstep(.14,1.0,dot(p,p));
    vec2 sky = sky_region.xy + UV*sky_region.zw;
    vec3 street = texture(vista,sky).rgb;
    street = mix(street,vec3(.92,.976,1.),.29);
    vec2 on_pier = deck_region.xy + UV*deck_region.zw;
    on_pier.x = 1.0-abs(mod(on_pier.x,2.0)-1.0);
    vec4 floorboard = texture(quay,on_pier);
    float cover = step(0.0,on_pier.y)*step(on_pier.y,1.0)*smoothstep(.34,.59,floorboard.a);
    street = mix(street,floorboard.rgb,cover);
    if (!painted) {street = vec3(dot(street,vec3(.26,.62,.12)));}
    COLOR = vec4(street,mask*weight);
}
