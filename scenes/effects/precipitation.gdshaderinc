// Distant streaks, beads on the near glass and impacts on the ground move at different rates.
float rain_hash(vec2 cell) {
    vec3 p = fract(vec3(cell.xyx) * vec3(.1031,.1030,.0973));
    p += dot(p,p.yzx+31.32);
    return fract((p.x+p.y)*p.z);
}

float streaks(vec2 uv, float seconds, float scale) {
    vec2 p = vec2(uv.x + uv.y * .117, uv.y) * vec2(72.,6.) * scale;
    float lane = rain_hash(vec2(floor(p.x),scale));
    p.y -= seconds*(6.+lane*5.);
    vec2 cell = floor(p);
    float f = rain_hash(cell);
    vec2 at = fract(p)-vec2(.19+.61*f,.5);
    float line = 1.-smoothstep(.008,.054,abs(at.x));
    float fall = smoothstep(-.23,.09,at.y)*(1.-smoothstep(.09,.12,at.y));
    return line*fall*smoothstep(.24,.89,f)*(.52+.48*lane);
}

// One droplet has a round foot and a receding tail. XY is the local glass normal.
vec4 wet_glass(vec2 uv,float seconds,float tiles) {
    vec2 grid = vec2(1.77778,1.)*tiles;
    vec2 p = uv*grid;
    float lane = rain_hash(vec2(floor(p.x),9.));
    p.y -= seconds*(.15+.38*lane);
    float id = rain_hash(floor(p));
    vec2 local = fract(p)-vec2(.14+.69*id,.54);
    local.x += .014*sin(p.y*3.+lane*22.);
    local.y += .085*sin(seconds*2.+id*73.);
    float radius = .024+.075*id*id;
    local.y *= .76;
    vec2 n = local/radius;
    float d = length(n);
    float tail = (1.-smoothstep(.016,.037,abs(local.x)))*smoothstep(-.30,-.055,local.y)*(1.-smoothstep(-.05,.0,local.y));
    float bead = (1.-smoothstep(.83,1.06,d))*smoothstep(.27,.66,id);
    float highlight = 1.-smoothstep(.06,.34,length(n-vec2(.26,.50)));
    float rim = smoothstep(.55,.88,d)*smoothstep(-.14,.71,n.y);
    return vec4(n*bead,bead*(rim*.68+highlight)-.28*bead*max(0.,-n.y),tail*smoothstep(.5,.93,id));
}

float wet_ground(vec2 uv,float seconds) {
    vec2 p = uv * vec2(14.,62.);
    float seed = rain_hash(floor(p));
    float t = fract(seconds*(.92+seed)+seed*16.);
    float d = length(fract(p)-.5);
    float ring = 1.-smoothstep(.008,.058,abs(d-t*.46));
    return ring*(1.-t)*smoothstep(.23,.95,seed)*smoothstep(.77,.92,uv.y);
}
