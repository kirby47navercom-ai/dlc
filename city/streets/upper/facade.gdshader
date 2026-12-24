shader_type canvas_item;
render_mode unshaded;

// The facade drops away into the haze below the balcony.
// Match the Sprite2D region's height in texels. Keep each course roughly at the roof scale.
uniform float course_height : hint_range(32.0, 320.0) = 160.0;
varying float depth;
varying vec4 tint;

void vertex() {
    depth = VERTEX.y / course_height + 0.5;
    tint = COLOR;
}

void fragment() {
    vec2 face = UV;
    float row = fract(depth * (640.0 / course_height));
    face.y += (row - depth) * course_height * TEXTURE_PIXEL_SIZE.y;
    vec4 brick = texture(TEXTURE, face);
    brick.a *= 1.0 - smoothstep(0.28, 0.95, depth);
    COLOR = brick * tint;
}
