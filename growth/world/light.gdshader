shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec4 shadow : source_color;
uniform vec4 sunlight : source_color;
uniform float strength : hint_range(0., 1.) = 0.0;
uniform bool dusk = false;
uniform float glint : hint_range(0.0,1.0) = 1.0;

void fragment() {
    vec3 base = textureLod(scene,SCREEN_UV,0.0).rgb;
    float y = dot(base, vec3(.2126,.7152,.0722));
    vec3 split = mix(shadow.rgb, sunlight.rgb, smoothstep(.18,.84,y));
    vec3 lit = base * (1.0 + (split - .7)*strength) + split*strength*.05;
    if (dusk) {
        float glow = max(0.0,1.0-length((SCREEN_UV-vec2(.78,.23))*vec2(1.55,.85)));
        vec3 twilight = mix(vec3(.115,.092,.225),vec3(1.0,.54,.23),smoothstep(.08,.89,y));
        lit = mix(lit * vec3(.93,.78,.82), twilight, .3);
        // Let the sky catch the sun without bleaching the existing paper whites.
        vec3 room = vec3(1.0) - smoothstep(vec3(0.73),vec3(1.0), lit);
        lit += room * (glow*glow*vec3(.38,.20,.058) + pow(y,5.)*vec3(.08,.086,.075)) * glint;
    }
    // Roll the top of the curve off before the 8-bit display can clip warm edges.
    vec3 peak = max(lit-.9,vec3(0.));
    lit = min(lit,vec3(.9)) + .1 * (1. - exp(-10. * peak));
    COLOR = vec4(lit,1.);
}
