shader_type canvas_item;
render_mode unshaded;
#include "res://case/post/punch.gdshaderinc"
uniform bool leather = false;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 center = vec2(0.52, 0.53);
uniform float radius = 0.29;
uniform float zoom = 1.65;
uniform bool brass = true;
varying vec4 opacity;
void vertex() { opacity = COLOR; }

void fragment() {
    vec2 p = (UV - region.xy) / region.zw;
    vec2 delta = p - center;
    float r = length(delta);
    float rim = 1.0 - smoothstep(0.008, 0.016, abs(r - radius));
    float glass = 1.0 - smoothstep(radius - 0.012, radius, r);
    vec2 sample_point = mix(p, center + delta / zoom, glass);
    vec4 sample_color = texture(TEXTURE, region.xy + region.zw * sample_point);
    if (leather) {
        sample_color = perforate(sample_color, leather_point(sample_point * vec2(596.,464.)), 0.0);
    }
    vec3 tint = brass ? vec3(0.98, 0.77, 0.40) : vec3(0.88);
    vec3 photo = brass ? sample_color.rgb : vec3(dot(sample_color.rgb, vec3(0.24, 0.64, 0.12)));
    float gleam = 0.16 * glass * exp(-230.0 * pow(abs(delta.x + delta.y + 0.23), 2.0));
    COLOR = vec4(mix(photo + gleam, tint, rim), max(rim, smoothstep(0.33, 0.57, sample_color.a))) * opacity;
}
