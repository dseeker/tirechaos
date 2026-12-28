shader_type spatial;
render_mode cull_disabled,diffuse_lambert,specular_disabled;
// Real photographed plant silhouettes with actual reduced geometry. Color-only
// at these small projected sizes; no two additional normal/ORM fetches or
// inverse model matrix per vertex. Physical collision/scoring is unaffected.
uniform sampler2D plant_color:source_color,filter_linear_mipmap;
uniform sampler2D plant_padded_color:source_color,filter_linear_mipmap;
uniform bool use_padded_plant_color=false;
uniform sampler2D plant_normal:hint_normal,filter_linear_mipmap;
uniform sampler2D plant_orm:filter_linear_mipmap;
uniform float wind_clock=0.0;
uniform vec3 tire_position=vec3(-999.0);
uniform float tire_motion=0.0;
uniform float height_m=.16;
uniform float wind_response=1.0;
uniform float lod_near=6.0;
uniform float lod_far=12.0;
varying float blade_weight;
void vertex(){
 vec3 origin=MODEL_MATRIX[3].xyz;
 float keep=1.0-smoothstep(lod_near,lod_far,distance(CAMERA_POSITION_WORLD,origin));
 blade_weight=clamp(VERTEX.y/max(height_m,.025),0.0,1.0);
 float wind=sin(origin.x*.28+origin.z*.24-wind_clock*1.6);
 float near_tire=1.0-smoothstep(.1,.8,length(origin.xz-tire_position.xz));
 VERTEX.x+=.035*wind*wind_response*blade_weight;
 VERTEX.y-=near_tire*tire_motion*.10*blade_weight;
 VERTEX*=keep;
 VERTEX.y-=.025*(1.0-keep);
}
void fragment(){
 vec4 tex=texture(plant_color,UV);
 // The original alpha and its .42-preserved mips remain authoritative.
 // Only RGB is supplied by the existing nearest-valid source padding.
 if(use_padded_plant_color)tex.rgb=texture(plant_padded_color,UV).rgb;
 ALPHA=tex.a;
 ALPHA_SCISSOR_THRESHOLD=.42;
 ALBEDO=tex.rgb*mix(.79,.98,blade_weight)*vec3(.94,1.0,.91);
 ROUGHNESS=.86;
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz,.55));
}
