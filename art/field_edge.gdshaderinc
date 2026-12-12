// Last step in both character fragment shaders, after palette and cloth effects.
#define EDGE_AT(coord) (texture(TEXTURE, (coord)).a * inside_frame((coord), REGION_RECT))
float coverage = smoothstep(0.34, 0.59, tex.a) * inside_frame(uv, REGION_RECT);

// A transparent gutter outside each region keeps adjacent cells out.
float outer = 0.0;
vec2 axis = vec2(ink_step.x, 0.0);
vec2 up = vec2(0.0, ink_step.y);
vec2 diag = ink_step * 0.707107;
vec2 cross_diag = vec2(diag.x, -diag.y);
outer = max(outer, EDGE_AT(uv+axis));
outer = max(outer, EDGE_AT(uv-axis));
outer = max(outer, EDGE_AT(uv+up));
outer = max(outer, EDGE_AT(uv-up));
outer = max(outer, EDGE_AT(uv+diag));
outer = max(outer, EDGE_AT(uv-diag));
outer = max(outer, EDGE_AT(uv+cross_diag));
outer = max(outer, EDGE_AT(uv-cross_diag));
float alpha = outline_px > 0.0 ? max(coverage, smoothstep(0.30, 0.68, outer)) : coverage;
COLOR = vec4(mix(vec3(1.0), tex.rgb, coverage / max(alpha, 0.0001)), alpha) * tint;
#undef EDGE_AT
