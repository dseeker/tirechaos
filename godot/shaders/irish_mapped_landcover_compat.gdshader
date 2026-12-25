shader_type spatial;
render_mode diffuse_lambert,specular_disabled;
#include "res://shaders/regional_landcover_common.gdshaderinc"
#include "res://shaders/irish_mapped_cover.gdshaderinc"
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec4 w=mapped_cover_weights(world_p);vec2 p=cover_domain(world_p.xz);
 vec2 a=terrain_uv(p,metric_scale.x,.17),b=terrain_uv(p,metric_scale.y,-.61),c=terrain_uv(p,metric_scale.z,1.17),d=terrain_uv(p,metric_scale.w,-.31);
 float dist=length(VERTEX);
 if(use_highland_light_field)NORMAL=normalize(mat3(VIEW_MATRIX)*cover_light_normal(world_p,world_n,dist));
 float foot=1.0+8.0*smoothstep(12.0,85.0,dist);
 ALBEDO=macro_grade(scan_color(w,a,b,c,d,foot),world_p,dist,true);
 SPECULAR=.20;ROUGHNESS=dot(w,vec4(.87,.90,.93,.84));
}
