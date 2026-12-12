shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float phase : hint_range(0., 1.) = 0.0;

void fragment(){
    float scan = UV.y - (phase * 1.4 - .2);
    float pulse = exp(-abs(scan)*125.0) + .37*exp(-abs(scan)*14.0);
    float bands = smoothstep(.85,.95,fract(FRAGCOORD.y/5.));
    vec2 grid = UV * vec2(23.,13.);
    vec2 cell = floor(grid);
    vec2 noise = fract(sin(vec2(dot(cell,vec2(7.2,71.)),dot(cell.yx,vec2(31.3,5.35))))*2861.4);
    vec2 p = abs(fract(grid)-.14-noise*.72);
    float gleam = (1.0-smoothstep(.0,.013,p.x*p.y+p.x*p.x*.09+p.y*p.y*.06)) *
                  (1.0-smoothstep(.0,.15,abs(scan-.09+noise.x*.16)));
    COLOR = vec4(vec3(.82,1.,.95)*pulse + vec3(1.,.73,.29)*gleam + bands*vec3(.035,.05,.041),sin(phase*3.14159));
}
