// World-metre geology field shared by desktop, web and optional clipmap.
// A fictional volcanic landscape: broad, irregular overlapping old flows,
// bleached ash, weathered oxidized scoria, and fresh dark exposed bedrock.
// The field is independent of camera, launch path and screenshot pose.
vec3 caldera_geology_weights(vec3 world_pos, vec3 world_normal, float hazard_distance) {
    vec2 p=world_pos.xz;
    vec2 v=p-vec2(50.0,0.0);
    float r=length(v),a=r>.001?atan(v.y,v.x):0.0;
    float slope=1.0-abs(normalize(world_normal).y);
    float warp=sin(p.x*.008+p.y*.004)*.54+sin(p.y*.012-p.x*.003)*.31;
    float strata=sin(a*5.0+r*.008+warp*2.7)*.48+sin(p.x*.021-p.y*.011+warp)*.30+sin(p.y*.039+p.x*.018)*.22;
    float ash_field=.50+.24*sin(p.x*.005+p.y*.009+warp)+.17*sin(p.x*.017-p.y*.013)+.09*sin(p.y*.046+p.x*.033);
    float fresh=1.0-smoothstep(8.0,95.0,hazard_distance);
    float high=smoothstep(100.0,730.0,world_pos.y);
    float bedrock=smoothstep(.07,.34,slope+strata*.065+fresh*.07);
    float scoria=smoothstep(-.26,.53,strata+(.42-fresh*.24)*high)*(1.0-bedrock)*.88;
    float ash=smoothstep(.22,.80,ash_field+.20*(1.0-high))*(1.0-bedrock)*(1.0-scoria)*.93;
    // Pack conditional masks; sum of final blend terms is one.
    return vec3(bedrock,scoria,ash);
}
vec3 caldera_geology_grade(vec3 base, vec3 weights) {
    float luminance=dot(base,vec3(.2126,.7152,.0722));
    vec3 neutral=mix(base,luminance*vec3(.89,.94,.98),.47);
    vec3 old_oxide=mix(base,luminance*vec3(1.19,.82,.59),.69);
    vec3 ash=mix(base,luminance*vec3(1.19,1.10,.99),.65)*1.23;
    vec3 cooled=mix(base,luminance*vec3(.72,.79,.84),.55)*.76;
    return mix(mix(mix(neutral,old_oxide,weights.y),ash,weights.z),cooled,weights.x*.83);
}
