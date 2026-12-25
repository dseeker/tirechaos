// Historical topography with authored basalt/scoria material classes.
// Geography drives local slope and altitude, not fictional radial channels.
// Source textures are genuine CC0 rock scans; no claim of sampled Kilauea
// lithology or historic mapped geological boundaries.
vec3 kilauea_basalt_weights(vec3 world_pos,vec3 world_normal) {
    vec2 p=world_pos.xz;
    float slope=1.0-clamp(abs(world_normal.y),0.0,1.0);
    float altitude=world_pos.y+500.0; // actual local datum
    float coarse=noise(p*.0047+vec2(29.3,17.1))*.68+noise(p*.019+vec2(51.7,8.2))*.32;
    float grains=noise(p*.061+vec2(7.5,31.2));
    float exposed=smoothstep(.055,.40,slope+(.5-coarse)*.08);
    float scoria=smoothstep(.23,.77,coarse*.74+grains*.26);
    float low=1.0-smoothstep(710.0,1060.0,altitude);
    // Rough compact cooled basalt on shelves; steep faces expose dense
    // dark fractured rock. Loose oxide/scoria collects on gentle terrain.
    float rock=.06+.80*exposed;
    float loose=(1.0-rock)*(.11+.42*scoria*(1.0-.45*low));
    return vec3(1.0-rock-loose,rock,loose);
}
vec3 kilauea_basalt_grade(vec3 color,vec3 weights) {
    // Measured scan values already dark on fractured basalt. Only the
    // warmer loose source is restrained to a charcoal/oxidized palette.
    float t=weights.z;
    return color*mix(vec3(.94,.97,.99),vec3(.76,.72,.69),t);
}
