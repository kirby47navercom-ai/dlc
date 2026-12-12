shader_type canvas_item;
render_mode unshaded;

uniform sampler2D draft : filter_nearest, repeat_disable;
uniform bool paired = true;
uniform float spread : hint_range(0.,1.) = 1.0;
uniform float appear : hint_range(0.,1.) = 1.0;
uniform vec2 dimensions = vec2(484.,211.);
varying vec4 tint;

void vertex() {
    tint = COLOR;
}

void fragment() {
    vec2 p = UV * dimensions;
    float fibre = sin(p.x*.11+p.y*.23)*2.2 + sin(p.x*.29-p.y*.33)*1.5;
    float tooth = fract(sin(dot(floor(p),vec2(12.19,59.27))) * 4523.63);
    vec2 d = min(UV,1.0-UV) * dimensions;
    float edge = smoothstep(0.,13.,min(d.x,d.y)+fibre+tooth*3.5-3.);
    float x = UV.x;
    vec2 uv = UV;
    if (paired) {
        // Both halves use the center of identical, unscaled apertures.
        uv.x += x < .5 ? .25 : -.25;
    }
    vec3 ink = texture(TEXTURE,uv).rgb;
    float wet = x + (fibre+tooth*3.)/dimensions.x;
    if (paired && x < .5) {
        ink = texture(draft,uv).rgb;
    } else if (paired && appear < 1.) {
        float front = mix(.45,1.04,appear);
        ink = mix(ink,texture(draft,uv).rgb,smoothstep(front-.016,front+.016,wet));
    }
    if (spread < 1.) {
        float limit = mix(-.05,1.06,spread);
        float width = abs(wet-limit);
        float gleam = (1.-smoothstep(.001,.022,width)) * (.43+.22*tooth);
        ink = mix(ink,vec3(1.,.87,.55),gleam);
    }
    COLOR = vec4(ink,edge) * tint;
}
