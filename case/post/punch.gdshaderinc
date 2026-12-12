// The letter, the strap, the bag lens and the evidence wheel share the same die.
// Both apertures are punched out. The second cutter has lost its top corner.
vec2 leather_point(vec2 point) {
    vec2 a = point - vec2(333.,205.);
    return vec2(dot(a,vec2(.92848,.37139)),dot(a,vec2(-.37139,.92848)));
}

float punch(vec2 p) {
    float right = step(0.,p.x);
    vec2 tip = vec2(abs(p.x)-28.,p.y);
    float rhombus = abs(tip.x) + abs(tip.y) - 16.;
    float cut = -tip.y - 8.5;
    return mix(rhombus,max(rhombus,cut),right);
}

vec4 perforate(vec4 base, vec2 p, float shine) {
    float d = punch(p);
    float rim = 1.-smoothstep(.65,2.4,abs(d-1.2));
    base.rgb = mix(base.rgb,vec3(.25,.11,.04),rim*.64);
    base.rgb = mix(base.rgb,vec3(1.,.86,.58),.74*rim*step(.0,p.y));
    base.a *= smoothstep(-.7,.7,d);
    vec3 gleam = vec3(1.,.82,.36) * exp(-max(0.,d)*.138);
    base.rgb += shine*gleam;
    return base;
}
