shader_type canvas_item;
render_mode unshaded;
#include "res://case/post/punch.gdshaderinc"

uniform bool painted = true;
uniform float opening : hint_range(0.,1.) = 1.;
uniform float gleam : hint_range(0.,1.) = 0.;
uniform vec2 sign_at = vec2(576.,55.);
varying vec4 tint;
varying float tilt;
varying float depth;

void vertex() {
    // The bottom half swings down along the existing horizontal paper crease.
    tint = COLOR;
    vec2 point = UV - .5;
    float u = max(0.,point.y * 2.);
    float arc = (1.-opening)*PI*.992;
    float lift = sin(arc);
    float bend = .72 * lift;
    float start = arc + lift * (.21*point.x - .32);
    float angle = start + .5*bend*u;
    float chord = u * (bend > .001 && u > 0. ? sin(.5*u*bend)/(.5*u*bend) : 1.);
    depth = chord*sin(angle);
    tilt = start + bend*u;
    vec2 leaf = vec2(point.x*680.,chord*cos(angle)*196.);
    leaf.x += depth*9.;
    VERTEX = point * vec2(680.,392.);
    if (point.y > 0.) {
        VERTEX = leaf / (1. - depth*.09);
    }
}

void fragment() {
    vec4 ink = texture(TEXTURE,UV);
    vec2 at = UV*vec2(680.,392.);
    float weave = fract(52.982*fract(dot(floor(at*1.4),vec2(.06711,.005837))));
    vec3 blank = mix(vec3(.91,.758,.53),vec3(.99,.91,.74),smoothstep(.48,.66,UV.y));
    if (UV.y > .5) {
        float light = abs(cos(tilt));
        if (cos(tilt)<0.) { ink.rgb = blank; }
        ink.rgb *= (.67+.33*light);
        ink.rgb += vec3(.12,.084,.04)*depth;
    } else {
        float cast = .5 + .5*cos((1.-opening)*PI);
        ink.rgb *= 1.-.16*sin(PI*opening)*exp(-abs(UV.y-cast)*14.);
    }
    ink.rgb += (weave-.54)*.035;
    vec4 print_color = perforate(ink,at-sign_at,gleam);
    if (!painted) { print_color.rgb = vec3(dot(print_color.rgb,vec3(.26,.62,.12))); }
    COLOR = print_color * tint;
}
