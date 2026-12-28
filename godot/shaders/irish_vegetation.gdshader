shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D plant_color:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D plant_padded_color:source_color,filter_linear_mipmap_anisotropic;
uniform bool use_padded_plant_color=false;
uniform sampler2D plant_normal:hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D plant_orm:filter_linear_mipmap_anisotropic;
uniform float wind_clock=0.0;
uniform vec3 tire_position=vec3(-999.0);
uniform float tire_motion=0.0;
uniform float height_m=.16;
uniform float wind_response=1.0;
uniform float lod_near=20.0;
uniform float lod_far=32.0;
varying float blade_weight;
varying float variation;
void vertex(){
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 // Smooth physical shrink into the turf before the spatial batch is culled.
 // No temporal dither, alpha fade, transparent blend or abrupt clump pop.
 float keep=1.0-smoothstep(lod_near,lod_far,distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz));
 blade_weight=clamp(VERTEX.y/max(height_m,.025),0.0,1.0);
 variation=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(14.7,27.1)))*43758.5453);
 float wind=.62*sin(wp.x*.31+wp.z*.21-wind_clock*1.65)+.26*sin(wp.x*.95-wp.z*.37-wind_clock*3.1)+.12*sin(wind_clock*5.4+wp.z*1.8);
 vec3 displace=vec3(.028,0.0,.047)*wind*wind_response;
 vec2 away=wp.xz-tire_position.xz;
 float d=length(away);
 float push=(1.0-smoothstep(.08,.72,d))*tire_motion*(1.0-smoothstep(.3,1.05,abs(wp.y-tire_position.y)));
 displace+=vec3(away.x,-.20,away.y)*push*.58;
 VERTEX+=inverse(mat3(MODEL_MATRIX))*displace*blade_weight*blade_weight;
 VERTEX*=keep;
 VERTEX.y-=.025*(1.0-keep);
}
void fragment(){
 vec4 tex=texture(plant_color,UV);
 // The original alpha and its .42-preserved mips remain authoritative.
 // Only RGB is supplied by the existing nearest-valid source padding.
 if(use_padded_plant_color)tex.rgb=texture(plant_padded_color,UV).rgb;
 // Real photographed alpha silhouette; no grey transparent cards.
 ALPHA=tex.a;
 ALPHA_SCISSOR_THRESHOLD=.42;
 // Mip-preserved alpha coverage is configured at texture import.
 ALBEDO=tex.rgb*mix(.86,1.07,variation)*mix(.82,1.0,blade_weight);
 vec2 orm=texture(plant_orm,UV).rg;
 AO=mix(1.0,orm.r,.48);
 ROUGHNESS=clamp(orm.g,.67,.99);
 SPECULAR=.24;
 NORMAL_MAP=texture(plant_normal,UV).rgb;
 NORMAL_MAP_DEPTH=.63;
 // Leaf planes still reflect their curvature; only partly soften towards up.
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz,.38));
 BACKLIGHT=ALBEDO*vec3(.34,.44,.21)*blade_weight;
}
