shader_type canvas_item;
render_mode unshaded;

// Stay inside the actual portrait. A neighbouring pose may share the atlas.
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool soft = false;
uniform bool painted = true;
uniform float interruption : hint_range(0.0, 0.04) = 0.0;
uniform float width : hint_range(0.0, 0.05) = 0.009;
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
    // 한 픽셀보다 가는 잔머리는 종이 오림선에 점으로 복제하지 않는다.
    vec2 footprint = fwidth(UV);
    vec2 halo = max(gap * 0.48, footprint * 0.55);
    float edge = ink.a;
    if (edge < 0.65) {
        edge = max(edge, texture(TEXTURE, inside_crop(UV + vec2(gap.x, 0.0))).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV - vec2(gap.x, 0.0))).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV + vec2(0.0, gap.y))).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV - vec2(0.0, gap.y))).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV + vec2(halo.x,0.0))).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV - vec2(halo.x,0.0))).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV + vec2(0.0,halo.y))).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV - vec2(0.0,halo.y))).a);
        vec2 diagonal = gap * 0.71;
        edge = max(edge, texture(TEXTURE, inside_crop(UV + diagonal)).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV - diagonal)).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV + vec2(diagonal.x, -diagonal.y))).a);
        edge = max(edge, texture(TEXTURE, inside_crop(UV + vec2(-diagonal.x, diagonal.y))).a);
    }
    vec3 paint = mix(border.rgb, ink.rgb, smoothstep(0.13, 0.79, ink.a));
    if (interruption > 0.0) {
        // 두 줄의 인쇄만 어긋난다. 얼굴 전체의 위치와 외곽선은 그대로 둔다.
        float slit = smoothstep(0.0, 0.009, 0.037 - abs(p.y - 0.405))
                   - smoothstep(0.0, 0.006, 0.013 - abs(p.y - 0.504));
        vec2 shift = vec2(interruption * slit * crop.z, 0.0);
        vec4 ghost = texture(TEXTURE, inside_crop(UV + shift));
        paint = mix(paint, ghost.rgb * vec3(0.73, 0.92, 0.99), abs(slit) * ghost.a * ink.a * 0.78);
    }
    if (!painted) {
        paint = vec3(dot(paint, vec3(0.26, 0.62, 0.12)));
    }
    float alpha = max(ink.a, smoothstep(0.42, 0.87, edge));
    if (soft) {
        alpha *= smoothstep(0.006, 0.095, min(p.x, 1.0 - p.x));
    }
    COLOR = vec4(paint, alpha) * tint;
}
