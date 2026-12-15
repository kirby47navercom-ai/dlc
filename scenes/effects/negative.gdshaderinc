// The film advances in discrete frames. Its clock belongs to the playback head, not TIME.
float emulsion_hash(vec2 p) {
    vec3 v = fract(p.xyx * vec3(.1031, .1030, .0973));
    v += dot(v, v.yzx + 33.33);
    return fract((v.x + v.y) * v.z);
}

float tracking(vec2 uv, float seconds) {
    float band = fract(.93 + seconds * .29);
    return 1.0 - smoothstep(.005, .044, abs(uv.y - band));
}

// Screen-space displacement in pixels. Keep the centre of the image in register.
vec2 gate_weave(vec2 uv, float seconds, float wind) {
    float frame = floor(seconds * 12.0);
    float edge = smoothstep(.15, .65, length((uv-.5)*vec2(1.24,1.0)));
    vec2 vibration = vec2(emulsion_hash(vec2(frame,1.)), emulsion_hash(vec2(frame,4.)))-.5;
    float slip = tracking(uv,seconds)*(.9+1.8*emulsion_hash(vec2(frame,floor(uv.y*186.))));
    return (vibration*vec2(1.35,1.85) + vec2(slip,wind*(5.+vibration.x*7.))) * edge;
}

vec3 develop_memory(vec3 c, vec2 uv, float seconds, float wind, float strength, float holes) {
    float frame = floor(seconds * 12.);
    vec2 paper = uv*vec2(1600.,900.);
    float edge = smoothstep(.13,.64,length((uv-.5)*vec2(1.25,1.)));
    float luma = dot(c,vec3(.25,.65,.1));
    vec3 silver = mix(vec3(.087,.11,.133),vec3(1.,.897,.692),luma);
    vec3 exposed = mix(c,silver,.27+.32*edge);
    // Short horizontal tracking fault, not an alternating full-frame flash.
    float roll = tracking(uv,seconds);
    float line = emulsion_hash(vec2(floor(paper.y),frame));
    float grain = emulsion_hash(floor(paper*.8)+vec2(frame,719.*frame))-.5;
    float stripe = sin(2.0944*floor(paper.y)+.6*frame);
    exposed += (grain*.108 + stripe*.027 + roll*(.09*line-.015)) * (.34+.66*edge);
    float side = min(uv.x,1.-uv.x);
    float scratch = .047+.071*emulsion_hash(vec2(2.,floor(frame*.16)));
    float abrasion = 1.-smoothstep(.00012,.00096,abs(side-scratch-.00061*sin(paper.y*.041+frame)));
    exposed += vec3(.96,.81,.52)*abrasion*smoothstep(.4,.8,line)*(.06+.12*edge);
    // A handful of flecks and the unexposed margin with moving registration holes.
    vec2 cell = vec2(uv.x*31.,uv.y*18.+frame*.37);
    float fleck = emulsion_hash(floor(cell)+frame);
    exposed += (1.-smoothstep(.009,.043,length(fract(cell)-.5)))*step(.977,fleck)*edge*.46;
    float y = paper.y + (frame+wind*6.)*11.0;
    vec2 h = abs(vec2(side*1600.-10.,mod(y,39.)-19.5))-vec2(3.6,7.4);
    float box = length(max(h,vec2(0.)))+min(max(h.x,h.y),0.)-2.4;
    float strip = 1.-smoothstep(17.,25.,side*1600.);
    vec3 base = mix(vec3(.135,.099,.062),vec3(.98,.826,.526),1.-smoothstep(-.75,.75,box));
    exposed = mix(exposed,base,holes*strip*.82);
    float leak = (1.-smoothstep(.0,.14,side))*smoothstep(.13,.87,.5+.5*sin(uv.y*5.+seconds*.83));
    exposed += (1.-exposed)*vec3(.88,.34,.088)*(leak*.39+wind*edge*.34);
    return mix(c,exposed,clamp(strength,0.,1.));
}
