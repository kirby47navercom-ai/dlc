shader_type canvas_item;
render_mode unshaded;

#include "res://city/book/leaf.gdshaderinc"

uniform bool verso = false;
varying float facing;
varying float rise;

void vertex() {
    vec3 arc = page_arc(UV.x,UV.y);
    VERTEX = project_leaf(arc,UV.y);
    facing = arc.z;
    rise = arc.y;
}

void fragment() {
    // The reverse is the destination page in reading order, never mirrored type.
    // Draw the outer curl last. A 2D mesh otherwise interleaves rows at the fold.
    bool recto = facing >= 0.;
    if (verso == recto) { discard; }
    float x = mix(gutter,extent.x,UV.x) * direction;
    vec2 at = spine + vec2(recto ? x : -x, (UV.y-.5)*extent.y);
    vec2 sample_at = at * SCREEN_PIXEL_SIZE;
    vec3 ink = recto ? textureLod(previous,sample_at,0.).rgb : textureLod(live,sample_at,0.).rgb;
    float turn = sin(PI*phase);
    float grazing = 1.-min(abs(facing),1.);
    float light = smoothstep(.05,.38,abs(facing)) * (1.-smoothstep(.38,.86,abs(facing)));
    float thin = smoothstep(.68,1.,grazing);
    vec3 parchment = vec3(1.,.90,.70);
    ink *= mix(vec3(1.),vec3(.67,.56,.47),grazing*grazing*turn);
    ink += (1.-ink)*parchment*(.34*light+.08*rise)*turn;
    ink = mix(ink,parchment,.49*thin*turn);
    float edge = paper_distance(UV);
    // One narrow highlight on the moving edge and a slightly darker cut below it.
    float cut = 1.-smoothstep(.75,2.5,-edge);
    float bevel = 1.-smoothstep(.6,2.8,abs(edge+3.1));
    ink = mix(ink,vec3(.5,.31,.17),cut*turn*.60);
    ink += (1.-ink)*parchment*bevel*.8*turn;
    COLOR = vec4(ink,1.-smoothstep(-1.,0.,edge));
}
