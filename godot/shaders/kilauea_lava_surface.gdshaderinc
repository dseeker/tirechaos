// Authored hot crust shading on surveyed terrain. SDF, measured terrain,
// collision and authored hazards unchanged. No new texture samplers.
// Lava is illustrative gameplay art, not historical eruption observation.
uniform bool kilauea_lava_surface=false;
vec4 kilauea_crust_field(vec2 p,float signed_distance,float clock,float footprint) {
    // Flow along a stable, coherent world axis; no grid-cell discontinuity.
    vec2 axis=normalize(vec2(.86,.51));
    vec2 chart=vec2(dot(p,axis),dot(p,vec2(-axis.y,axis.x)));
    chart.x-=clock*.24;
    float large=noise(chart/vec2(11.0,6.0)+vec2(11.9,37.1));
    float lobe=noise(chart/vec2(3.1,1.3)+vec2(41.8,13.3));
    float warp=noise(chart/vec2(2.4,.83)+vec2(61.5,9.7))-.5;
    float fine=noise(vec2(chart.x/.85,(chart.y+warp*.45)/.28)+vec2(27.1,7.4));
    fine=mix(fine,.5,smoothstep(.10,.48,footprint));
    float heat=large*.56+lobe*.34+fine*.10;
    float opening=smoothstep(.59,.83,heat);
    float phase=chart.x*3.1+warp*3.9+sin(chart.y*1.35+lobe*2.7)*1.8;
    float fold=pow(.5+.5*cos(phase),2.3);
    fold=mix(fold,.5,smoothstep(.16,.85,footprint));
    float aa=.045+clamp(footprint*.065,0.,.16);
    float fracture=(1.-smoothstep(.055,.055+aa,abs(cos(phase))))*smoothstep(.43,.75,heat);
    fracture*=1.-smoothstep(.12,1.2,footprint);
    // Fewer ephemeral bubble crowns and no sharp sub-pixel flicker.
    vec2 cell=floor(chart/.8),local=fract(chart/.8)-.5;
    float age=fract(clock*.28+hash(cell+vec2(7.,81.)));
    float ring=(1.-smoothstep(.016,.052+aa,abs(length(local)-mix(.045,.15,age))))*sin(age*3.14159265);
    ring*=smoothstep(.90,.99,hash(cell+vec2(26.,79.)))*opening*(1.-smoothstep(.10,.45,footprint));
    float inside=smoothstep(.02,1.0,max(0.,-signed_distance));
    float exposed=clamp(opening*.85+fracture*.35+ring*.20,0.,1.)*inside;
    float temp=clamp(.42+.51*heat+.17*opening,0.,1.);
    return vec4(exposed,temp,fold,ring);
}
vec3 kilauea_crust_radiance(vec4 field){
    // Fixed scene-linear radiance envelope, isolated emissive openings.
    // Approximate fictional incandescent rock, not measured temperature.
    vec3 hue=mix(vec3(1.,.064,.004),vec3(1.,.34,.036),smoothstep(.49,.94,field.y));
    return hue*field.x*mix(1050.,2600.,field.y);
}
