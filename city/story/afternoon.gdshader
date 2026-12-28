shader_type canvas_item;
render_mode unshaded;

// Sky above the same post office roofs, just out of focus behind the two friends.
uniform sampler2D town : source_color, filter_linear, repeat_disable;
uniform vec2 center = vec2(0.353, 0.218);
uniform vec2 field = vec2(0.286, 0.402);
uniform vec4 sun : source_color = vec4(1.,.855,.56,1.);
uniform float daylight : hint_range(0.,1.) = 1.;
uniform float detail : hint_range(0.,1.) = 1.;
uniform float overcast : hint_range(0.,1.) = 0.;
varying vec4 opacity;

void vertex() {
    opacity = COLOR;
}

void fragment() {
    vec2 uv = center + (UV-.5)*field;
    vec3 sky = texture(town,uv).rgb * .2;
    vec2 step_uv = vec2(.00196, .0049);
    for (int i = 0; i < 8; i++) {
        float a = float(i)*.785398;
        sky += .1*texture(town,uv+step_uv*vec2(cos(a),sin(a))).rgb;
    }
    sky = mix(sky,dot(sky,vec3(.3,.6,.1))*vec3(.86,.88,.96),overcast);
    vec2 offset = (UV-vec2(.32,.26))*vec2(1.62,1.);
    float light = exp(-2.7*dot(offset,offset))*(1.-.7*overcast);
    vec3 air = mix(vec3(.995,.905,.723),sky,.92-.52*light*daylight);
    air += daylight * light*sun.rgb*.21;
    float grey = dot(air,vec3(.26,.62,.12));
    COLOR = vec4(mix(vec3(grey),air,detail),1.) * opacity;
}
