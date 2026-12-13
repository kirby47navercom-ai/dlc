shader_type canvas_item;
render_mode unshaded;

// The hem is the leading edge. Draw the painted sky up behind it as the lift turns.
uniform float opening : hint_range(0.0, 1.0) = 0.0;
uniform float drop : hint_range(0.3, 0.85) = 0.604;
uniform float drape : hint_range(0.0, 0.08) = 0.034;
uniform float seams : hint_range(3.0,12.0,1.0) = 6.0;
uniform vec4 linen : source_color = vec4(1.0,0.915,0.752,1.0);
uniform vec4 piping : source_color = vec4(0.76,0.44,0.19,1.0);

void fragment() {
    float pull = smoothstep(0.0,1.0,opening);
    float stroke = 0.69*pull;
    float fold = UV.x*seams + sin(TIME*0.59 + UV.x*17.)*UV.y*0.022;
    float half_turn = fract(fold)-0.5;
    float scallop = 1.0-4.0*half_turn*half_turn;
    float flutter = 0.005*sin(TIME*1.6+fold*7.0);
    float ridge = drop - stroke + drape*scallop + flutter * (1.0+2.7*sin(pull*3.141593));
    float pos = ridge-UV.y;
    vec2 sample_uv = vec2(fold/seams,0.045+0.98*(drop - pos));
    sample_uv.x += 0.0015*sin(fold*40.0+TIME*0.32);
    vec3 paint = texture(TEXTURE,clamp(sample_uv,vec2(0.001),vec2(0.999))).rgb;
    float shadow = pow(abs(half_turn*2.0),5.0);
    float rib = sin(fold*50.+flutter*60.)*.041 + sin(fold*18.)*.065;
    float weave = sin(UV.x*3111.) * sin((UV.y+stroke)*1471.) * .025;
    vec3 color = mix(paint,linen.rgb,.15)*(1.0 - shadow*0.29 - UV.y*.25 + rib + weave);
    float selvage = 1.0-smoothstep(.002,.009,0.5-abs(half_turn));
    color = mix(color,linen.rgb,selvage*.47);
    float collar = 1.0-smoothstep(.039,.041,pos);
    float braid = (sin(pos*590.)+1.)*.5;
    float fringe = 1.-smoothstep(.0007,.0027,abs(pos-.058));
    vec3 thread = mix(piping.rgb*0.64,vec3(.99,.8,.49),braid);
    color = mix(color,thread,collar);
    color = mix(color,linen.rgb,fringe);
    float tassel = step(fract(fold*24.),0.62)*(.022+.006*sin(fold*60.));
    float draped = smoothstep(-.002,0.0,pos+tassel);
    float shade = 0.30*smoothstep(-.13,-.02,pos);
    COLOR = vec4(mix(vec3(.12,.08,.09),color,draped),mix(shade,1.,draped));
}
