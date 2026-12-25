shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, blend_mix, diffuse_lambert;
// Decorative lightweight seeded spindrift/ash field, independent of physics.
uniform bool ash=false;
uniform float gust_speed=4.0;
uniform float drift_alpha=0.20;
uniform float weather_clock=0.0;
varying float brightness;
void vertex(){
    vec4 r=INSTANCE_CUSTOM;
    float t=weather_clock;
    vec3 local=vec3(fract(r.x+t*gust_speed/24.0)*24.0-12.0,
        fract(r.y+t*(ash?0.10:0.018))*4.2-0.8,
        fract(r.z-t*gust_speed*0.32/24.0)*24.0-12.0);
    local.y+=sin(t*0.85+r.x*26.0)*0.32;
    float s=mix(0.013,0.046,r.w);
    if(ash){s*=0.85;}
    // Use the active camera axes for a soft particle billboard.
    vec3 center=(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz+local,1.0)).xyz;
    MODELVIEW_MATRIX=mat4(vec4(s*(ash?1.0:1.55),0,0,0),vec4(0,s,0,0),vec4(0,0,s,0),vec4(center,1));
    brightness=mix(0.55,1.0,r.w);
}
void fragment(){
    vec2 p=UV*2.0-1.0;
    float soft=1.0-smoothstep(0.18,1.0,dot(p,p));
    ALPHA=soft*drift_alpha*brightness;
    ALBEDO=ash?vec3(0.16,0.12,0.095):vec3(0.82,0.89,0.96);
    BACKLIGHT=ALBEDO*0.4;
    ROUGHNESS=1.0;
}
