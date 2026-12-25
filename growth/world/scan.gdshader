shader_type canvas_item;
render_mode unshaded;

// Read the field after its display filter and before the dialogue and workshop.
#include "res://scenes/effects/ink_palette.gdshaderinc"

uniform sampler2D paper : hint_screen_texture, repeat_disable, filter_nearest;
uniform float phase : hint_range(0., 1.) = 0.0;
uniform int tier : hint_range(0, 2) = 0;
uniform vec2 focus = vec2(0.5, 0.5);
uniform float previous_block = 1.0;
uniform int previous_grade = 7;
uniform float previous_rate = 0.0;
uniform vec4 brass : source_color = vec4(1., .74, .34, 1.);

uniform vec4 pen : source_color = vec4(.14,.24,.28,1.0);
uniform vec2 detective = vec2(.5,.6);
uniform float pulp : hint_range(0.0,2.0) = 1.;
uniform bool painted = true;

// Keep the grain fixed to the sheet while a wet edge advances across it.
float hash_at(vec2 p) {
    vec3 a = fract(p.xyx * vec3(.1031,.1030,.0973));
    a += dot(a,a.yzx + 33.33);
    return fract((a.x+a.y) * a.z);
}

float tooth(vec2 p) {
    vec2 i = floor(p);
    vec2 w = smoothstep(vec2(0.),vec2(1.),fract(p));
    vec2 step_x = vec2(1.,0.);
    return mix(mix(hash_at(i),hash_at(i+step_x),w.x),
               mix(hash_at(i+step_x.yx),hash_at(i+1.),w.x),w.y) - .5;
}

// Simulate the outgoing palette and sampling grid on the live scene only.
// No screenshot of the workshop or saved copy of a previous district.
vec3 old_print(vec2 uv, vec2 cell) {
    vec3 ink = textureLod(paper, (floor(uv/cell) + .5) * cell, 0.).rgb;
    return print_palette(ink,previous_grade);
}

void fragment() {
    // One design pixel. Old dots and paper grain keep their size on a 4K screen.
    vec2 px = SCREEN_PIXEL_SIZE * max(1.,1./(900.*SCREEN_PIXEL_SIZE.y));
    vec2 pos = SCREEN_UV;
    vec2 grain_at = pos / px;
    vec2 metric = vec2(px.y / px.x, 1.0);
    vec2 centre = clamp(focus,vec2(0.),vec2(1.));
    vec2 span = (pos-centre)*metric;
    float farthest = length(max(centre,1.0-centre)*metric);
    float life = smoothstep(.0,.14,phase) * (1. - smoothstep(.72,1.,phase));
    float distance = length(span);
    float limit = tier == 2 ? farthest + .14 : (tier == 1 ? .96 : .49);
    float front = mix(-.08,limit,1. - pow(1. - phase,1.48));
    float edge = distance - front;
    float opacity = 0.;
    vec3 ink = vec3(0.);
    if (tier == 2) {
        // Reconstruct the previous block size from the current playfield, never the workshop.
        ink = old_print(pos,previous_block > 1. ? px * previous_block : SCREEN_PIXEL_SIZE);
        if (previous_rate > 0.) {
            // Before a frame-rate upgrade, expose the page one impression at a time.
            float step_count = clamp(previous_rate * .45,3.,16.);
            float shutter = fract(phase * step_count);
            ink *= 1.0 - .086 * (1.-shutter) * life;
        }
        opacity = step(0.,edge);
    }
    if (abs(edge) < .18) {
        float grain = hash_at(floor(grain_at * .86));
        float fibre = tooth(grain_at * vec2(.036,.063)) * .037 + tooth(grain_at * .011) * .074;
        edge += pulp * (fibre + (grain-.5)*.006);
        if (tier == 2) {
            opacity = smoothstep(-.012,.01,edge);
        }
        float nib = 1. - smoothstep(.001,.006,abs(edge));
        float trail = 1. - smoothstep(.008,.066,abs(edge+.012));
        float fleck = smoothstep(.55,.92,grain);
        float outline = 0.;
        if (tier == 2 && abs(edge)<.064) {
            vec3 source = textureLod(paper,pos,0.).rgb;
            vec3 near_ink = textureLod(paper,pos+px*vec2(1.7,-1.7),0.).rgb;
            outline = smoothstep(.07,.4,length(source - near_ink));
        }
        float dry = smoothstep(-.48,.24,tooth(grain_at*.023)+(grain-.35)*.6);
        float accent = (nib * (.55+.41*dry) + trail * (.22*fleck+.32*outline));
        if (tier == 1) {
            accent += (.16+.32*dry)*(1.-smoothstep(.001,.005,abs(edge+.075)));
        }
        // Keep the detective's eyes and the owl's face clear of the fresh line.
        float mask = smoothstep(.085,.148,length((pos-detective)*metric)) * smoothstep(.064,.108,distance);
        float wet = clamp(accent * life * mask,0.,1.);
        float leaf = smoothstep(-.006,.003,edge+grain*.004);
        vec3 pigment = mix(pen.rgb,brass.rgb+.13,leaf);
        if (!painted) {
            pigment = vec3(mix(.13,.86,leaf));
        }
        float alpha = opacity + wet*(1.-opacity);
        ink = mix(ink,pigment,wet/max(alpha,.0001));
        opacity = alpha;
    }
    COLOR = vec4(ink,opacity);
}
