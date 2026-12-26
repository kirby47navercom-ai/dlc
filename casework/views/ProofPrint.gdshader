shader_type canvas_item;
render_mode unshaded;

// A single, already composed print. Neither the street nor the type on
// the page passes through this material.
uniform bool color_back = false;
uniform float exposure : hint_range(0, 1) = 0.0;
uniform float grain : hint_range(1, 14) = 8.0;
uniform float fade : hint_range(0, 1) = 1.0;
uniform bool still_frame = false;
uniform vec2 subject = vec2(.66, .5);
uniform vec4 wash : source_color = vec4(.99, .91, .74, 1.0);

float paper(vec2 p) {
    return fract(52.982 * fract(dot(p, vec2(.06711, .00583))));
}

void fragment() {
    vec2 cell = TEXTURE_PIXEL_SIZE * grain;
    vec2 dot_at = clamp((floor(UV / cell) + .5) * cell, vec2(0.0), vec2(1.0));
    vec3 draft = texture(TEXTURE, dot_at).rgb;
    vec3 fine = texture(TEXTURE, UV).rgb;
    float fibre = paper(floor(UV / TEXTURE_PIXEL_SIZE)) - .5;
    vec2 axis = (UV-subject)*vec2(1.0,.78);
    float d = length(axis) + .009 * fibre;
    float edge = exposure * 1.17 - .15;
    float developed = still_frame ? 1.0 : 1.0-smoothstep(edge-.12,edge+.12,d);
    if (!color_back) {
        fine = vec3(dot(fine,vec3(.26,.62,.12)));
        draft = vec3(dot(draft,vec3(.26,.62,.12)));
    }
    draft = floor(draft * 8.0 + .5) * .125;
    vec3 ink = mix(draft, fine, developed);
    vec2 margin = min(UV,vec2(1.0)-UV) / TEXTURE_PIXEL_SIZE;
    float line = min(margin.x,margin.y);
    ink = mix(ink, color_back ? wash.rgb : vec3(.94), .06 + .18 * (1.0-smoothstep(.0,28.0,line)));
    ink += fibre*.024;
    float weight = smoothstep(.0,3.0,line+fibre*3.0);
    COLOR = vec4(ink,weight*fade)*COLOR.a;
}
