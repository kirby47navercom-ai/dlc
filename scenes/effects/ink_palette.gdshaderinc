// The live prototype, the old side of the wash and the album share these inks.
vec3 print_palette(vec3 ink, int level) {
    if (level == 0) {
        float y = dot(ink,vec3(.27,.63,.10));
        float chroma = max(ink.r,max(ink.g,ink.b)) - min(ink.r,min(ink.g,ink.b));
        return vec3(chroma > .025 ? .14 : floor(y*10.0+.5)/10.0);
    }
    if (level < 3) {
        float steps = level == 1 ? 4.0 : 12.0;
        return floor(ink*steps+.5)/steps;
    }
    return ink;
}
