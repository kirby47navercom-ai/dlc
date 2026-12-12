shader_type canvas_item;
render_mode unshaded;
#include "res://art/field_ink.gdshaderinc"

varying float size_px;
uniform float swing = 0.0;
uniform float lift = 0.0;
uniform bool owl = false;
uniform bool rim = false;
uniform bool eyes = false;
uniform bool print = false;
uniform bool enamel = false;
uniform float glint_period : hint_range(1.5,10.0,.1) = 5.55;
varying vec2 local;
varying vec4 tint;

void vertex() {
    size_px = length(MODEL_MATRIX[0].xy);
    ink_step = pad_ink(VERTEX, UV, VERTEX_ID % 4, TEXTURE_PIXEL_SIZE, size_px);
    local = VERTEX * size_px;
    tint = COLOR;
}

void fragment() {
    vec2 uv = UV;
    if (!owl) {
        // Local coordinates are relative to the boots in all detective clips.
        float tail = smoothstep(24.0, 65.0, -local.x) * smoothstep(-145.0, -65.0, local.y);
        float hem = smoothstep(-68.0, -41.0, local.y) * (1.0-smoothstep(-35.0,-27.0,local.y))
                  * smoothstep(11.0, 24.0, -local.x);
        // Keep both the boot line and the face clear of the ponytail's motion.
        float cloth = 1.0 - smoothstep(-41.0, -24.0, local.y);
        uv += TEXTURE_PIXEL_SIZE / size_px * cloth * vec2(swing * (tail + hem * .4), lift * (tail * .72 + hem * .22));
    }
    vec4 tex = texture(TEXTURE, uv);
    if (!owl) { tex.rgb = field_palette(tex.rgb); }
    if (!print) {
        float luma = dot(tex.rgb, vec3(.2126,.7152,.0722));
        tex.rgb = mix(vec3(luma), tex.rgb, 0.55);
    }
    if (!owl && eyes) {
        float ruby = max(0.0, tex.r - max(tex.g,tex.b)) * smoothstep(-20.0,5.0,local.x)
                     * (1.0-smoothstep(-102.0,-86.0,local.y));
        tex.r += 0.19 * ruby * (1.0-tex.r);
    }
    if (rim) {
        float a = texture(TEXTURE, uv + vec2(1.5,-1.5)*TEXTURE_PIXEL_SIZE/size_px).a;
        tex.rgb += (1.0-tex.rgb) * (1.0-smoothstep(0.22,0.86,a)) * vec3(0.87,0.6,0.27);
        if (owl || enamel) {
            float flash = fract(TIME / glint_period + dot(local,vec2(.0032,.0015)));
            float mask = smoothstep(.14,.49,dot(tex.rgb,vec3(.213,.715,.072)));
            float shine = (1.0-smoothstep(.0,.054,abs(flash-.5))) * mask;
            tex.rgb += (1.0-tex.rgb) * shine * vec3(1.,.88,.56) * (owl ? .72 : .29);
        }
    }
    #include "res://art/field_edge.gdshaderinc"
}
