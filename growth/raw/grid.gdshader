shader_type canvas_item;
render_mode unshaded;
uniform int grade = 0;
uniform bool floor_band = false;
uniform vec2 span = vec2(6600.0, 960.0);
void fragment(){
    vec2 id = UV * span;
    float depth = clamp(1.0 - (span.y - id.y) / 960.0, 0.0, 1.0);
    vec2 tile = fract(id / 64.0);
    float lines = 1.0 - step(0.185,min(tile.x,tile.y));
    // Keep both black props and the paper silhouette distinct after quantization.
    vec3 sky = vec3(0.48 + lines * 0.043);
    vec3 floor_color = vec3(0.28 + lines*0.10);
    if (grade > 0) {
        sky = mix(vec3(0.42,0.62,0.78),vec3(1.0,0.887,0.68),depth) + lines*0.035;
        floor_color = vec3(0.39,0.29,0.24) + lines*0.13;
    }
    if (floor_band && UV.y < 0.08) {floor_color *= 0.36;}
    COLOR = vec4(floor_band ? floor_color : sky,1.0);
}
