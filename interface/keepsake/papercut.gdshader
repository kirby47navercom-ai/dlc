shader_type canvas_item;
render_mode unshaded;

// Stay inside the actual portrait. A neighbouring pose may share the atlas.
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool soft = false;
uniform bool painted = true;
uniform float width : hint_range(0.0, 0.05) = 0.018;
uniform vec4 border : source_color = vec4(1.0, 0.989, 0.931, 1.0);
varying vec4 tint;

void vertex() {
    tint = COLOR;
}

vec2 inside_crop(vec2 uv) {
    vec2 margin = crop.zw * 0.003;
    return clamp(uv, crop.xy + margin, crop.xy + crop.zw - margin);
}

void fragment() {
    vec4 ink = texture(TEXTURE, UV);
    vec2 p = (UV - crop.xy) / crop.zw;
    vec2 gap = width * crop.zw;
    float edge = ink.a;
    if (edge < 0.65) {
        edge = max(edge, texture(TEXTURE, inside_crop(UV + vec2(gap.x, 0.0))).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV - vec2(gap.x, 0.0))).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV + vec2(0.0, gap.y))).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV - vec2(0.0, gap.y))).a);
        vec2 diagonal = gap * 0.71;
        edge = max(edge, texture(TEXTURE, inside_crop(UV + diagonal)).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV - diagonal)).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV + vec2(diagonal.x, -diagonal.y))).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV + vec2(-diagonal.x, diagonal.y))).a);
    }
    vec3 paint = mix(border.rgb, ink.rgb, smoothstep(0.34, 0.59, ink.a));
    if (!painted) {
        paint = vec3(dot(paint, vec3(0.26, 0.62, 0.12)));
    }
    float alpha = smoothstep(0.36, 0.68, edge);
    if (soft) {
        alpha *= smoothstep(0.006, 0.095, min(p.x, 1.0 - p.x));
    }
    COLOR = vec4(paint, alpha) * tint;
}
