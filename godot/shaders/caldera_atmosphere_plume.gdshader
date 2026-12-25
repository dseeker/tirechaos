shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Original world-anchored low-cost participating-media impostor. The
// Forward+ path adds local lit FogVolumes; Compatibility never loads those.
// This pass remains visible at kilometre scale beyond the froxel range.
uniform float visual_clock=0.0;
uniform float scene_luminance=1.0;
uniform vec2 sun_screen=vec2(-0.45,0.65);
varying vec4 tint;
varying float grain_seed;
void vertex(){
    float sx=length(MODEL_MATRIX[0].xyz),sy=length(MODEL_MATRIX[1].xyz);
    MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*sx,0.0),vec4(INV_VIEW_MATRIX[1].xyz*sy,0.0),vec4(INV_VIEW_MATRIX[2].xyz,0.0),MODEL_MATRIX[3]);
    tint=COLOR;grain_seed=INSTANCE_CUSTOM.r*73.0;
}
float hash21(vec2 p){p=fract(p*vec2(.117,.173));p+=dot(p,p+19.19);return fract(p.x*p.y);}
float noise21(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
void fragment(){
    vec2 p=UV*2.0-1.0;
    vec2 drift=vec2(visual_clock*.015,-visual_clock*.028);
    float coarse=noise21(p*3.1+grain_seed+drift)*.58;
    float detail=noise21(p*7.9+grain_seed*.41+drift*1.6)*.27;
    float wisps=noise21(p*18.0+grain_seed*.76+drift*2.5)*.15;
    float turbulent=coarse+detail+wisps;
    float r=length(p)+(.49-turbulent)*.42;
    float envelope=1.0-smoothstep(.22,1.04,r);
    float opacity=tint.a*envelope*smoothstep(.15,.80,turbulent);
    // Soft illumination on the sun-facing lobe, neutral dark internal ash
    // and diffuse white vapor. No emissive orange smoke or hard billboard edge.
    float edge_light=clamp(.65+.25*dot(p,sun_screen)+.26*turbulent,.34,1.01);
    float thickness=1.0-smoothstep(.15,.74,envelope*turbulent);
    ALBEDO=tint.rgb*(edge_light+.13*thickness)*scene_luminance;
    ALPHA=opacity;
}
