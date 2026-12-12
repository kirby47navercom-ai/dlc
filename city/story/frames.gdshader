shader_type canvas_item;
render_mode unshaded;

uniform float pixel : hint_range(1.,11.) = 1.;
uniform float pigment : hint_range(0.,1.) = 1.;
uniform float backlight : hint_range(0.,.3) = .075;
varying vec4 tint;

void vertex() { tint = COLOR; }

void fragment() {
    // The sprite advances through a 4×6 contact sheet. Sample only inside its own cel.
    vec2 points = vec2(textureSize(TEXTURE,0));
    vec2 cell = points / vec2(4.,6.);
    vec2 uv = UV * points;
    vec2 base = floor(uv / cell)*cell;
    vec2 point = uv-base;
    float scale = max(1.,pixel*.6);
    if (scale > 1.) { point = (floor(point/scale) + .5)*scale; }
    vec2 st = (base+clamp(point,vec2(.5),cell-.5))/points;
    vec4 figure = texture(TEXTURE,st);
    vec2 dist = (point/cell-vec2(.21,.20))*vec2(1.7,1.);
    figure.rgb += vec3(1.,.74,.41) * backlight * exp(-4.2*dot(dist,dist));
    vec3 graphite = vec3(dot(figure.rgb,vec3(.26,.62,.12)));
    figure.rgb = mix(graphite,figure.rgb,pigment);
    COLOR = figure*tint;
}
