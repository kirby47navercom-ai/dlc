shader_type canvas_item;
render_mode unshaded;

// A book cloth endpaper made from the same illustrated city map.
// The long edge follows the uninterrupted edge of the game.
uniform bool above = false;
uniform bool trailing = false;
uniform vec4 shadow : source_color = vec4(0.044,0.091,0.124,1.0);
uniform vec4 weave : source_color = vec4(0.151,0.286,0.308,1.0);
uniform vec4 foil : source_color = vec4(0.764,0.605,0.355,1.0);

float line(float point, float width) {
    return 1.0 - smoothstep(max(0.0,width-0.8),width+0.8,abs(point));
}

void fragment() {
    vec2 extent = 1.0 / SCREEN_PIXEL_SIZE;
    float aspect = TEXTURE_PIXEL_SIZE.y / TEXTURE_PIXEL_SIZE.x;
    vec2 art = extent / vec2(aspect,1.0);
    vec2 crop = art/max(art.x,art.y);
    vec2 align_on_map = above ? vec2(0.5,0.0) : vec2(0.0,0.5);
    if (trailing) {
        align_on_map = 1.0 - align_on_map;
    }
    vec2 at = align_on_map * (1.0-crop) + UV * crop;
    float plate = dot(texture(TEXTURE,at).rgb,vec3(0.32,0.52,0.16));
    vec2 coord = above ? UV.yx : UV;
    vec2 bounds = above ? extent.yx : extent;
    // Distance from the folds, measured in design-space pixels.
    float fold = (trailing ? coord.x : 1.0-coord.x) * bounds.x;
    float end = min(coord.y,1.0-coord.y) * bounds.y;
    vec3 dye = mix(shadow.rgb,weave.rgb,smoothstep(0.1,1.0,plate)*0.76);
    dye *= 0.68+0.32*smoothstep(0.0,85.0,min(fold,end));
    float ruled = max(line(fold-3.0,1.0),line(fold-9.0,0.38)*0.45);
    float t = length(vec2(fold-9.0,end-24.0));
    float corner = line(t-4.3,0.75)*step(9.0,fold);
    float edge = max(ruled,corner);
    COLOR = vec4(mix(dye,foil.rgb,edge*0.62),1.0);
}
