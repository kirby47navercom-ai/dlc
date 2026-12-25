// Local coordinates are measured from the stitching, in units of one leaf.
// Integrate a rotating tangent along the page. Its arc length stays constant.
// Page geometry is authored on this sheet at every render resolution.
const vec2 SHEET = vec2(1600.,900.);
uniform float phase : hint_range(0.0,1.0) = 0.4;
uniform float direction = 1.0;
uniform vec2 spine = vec2(800.,421.);
uniform vec2 extent = vec2(679.,760.);
uniform float curl : hint_range(0.,2.4) = 1.58;
uniform float twist : hint_range(0.,.92) = .45;
uniform float gutter = 6.;
uniform sampler2D previous : filter_linear, repeat_disable;
uniform sampler2D live : hint_screen_texture, filter_linear, repeat_disable;

vec3 page_arc(float u, float v) {
    float angle = phase * PI;
    float lifted = max(0.,sin(angle));
    float bend = curl * lifted;
    // The reader lifts the bottom corner first. No point on the spine moves.
    float middle = angle + twist * lifted * (v-.40);
    float theta = middle + (u-.5)*bend;
    float half_arc = .5 * u * bend;
    float chord = half_arc < .0001 ? u : u*sin(half_arc)/half_arc;
    float half_angle = middle - .5*bend + half_arc;
    return vec3(chord*cos(half_angle),chord*sin(half_angle),cos(theta));
}

vec2 project_leaf(vec3 arc, float v) {
    float depth = max(0.,arc.y);
    float perspective = 1./(1.-.065*depth);
    float y = (v-.5)*extent.y - depth*8.;
    float x = arc.x*(extent.x-gutter) + gutter*cos(PI*phase);
    return vec2(direction*x,y)*perspective;
}

// The paper is rounded only at its two free corners.
float paper_distance(vec2 st) {
    vec2 edge = vec2((st.x-1.)*(extent.x-gutter),(abs(st.y-.5)-.5)*extent.y);
    vec2 c = edge + 21.;
    return min(max(c.x,c.y),0.) + length(max(c,vec2(0.))) - 21.;
}
