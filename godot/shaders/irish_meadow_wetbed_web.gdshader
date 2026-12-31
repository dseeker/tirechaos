shader_type spatial;
render_mode diffuse_lambert,specular_disabled;
#include "res://shaders/regional_landcover_common.gdshaderinc"
#include "res://shaders/irish_meadow_wetbed.gdshaderinc"
#include "res://shaders/irish_meadow_bank_surface.gdshaderinc"
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec4 w=cover_weights(world_p);vec2 p=cover_domain(world_p.xz);
 vec2 a=terrain_uv(p,metric_scale.x,.17),b=terrain_uv(p,metric_scale.y,-.61),c=terrain_uv(p,metric_scale.z,1.17),d=terrain_uv(p,metric_scale.w,-.31);
 float dist=length(VERTEX);
 w=meadow_distance_weights(w,world_p,dist);
 if(use_highland_light_field)NORMAL=normalize(mat3(VIEW_MATRIX)*cover_light_normal(world_p,world_n,dist));
 float foot=1.0+8.0*smoothstep(12.0,85.0,dist);
 ALBEDO=macro_grade(scan_color(w,a,b,c,d,foot),world_p,dist,true);
 SPECULAR=.20;ROUGHNESS=dot(w,vec4(.87,.90,.93,.84));
 float wet=wetbed_weight(world_p);
 float damp=wetbank_surface_weight(world_p,wet,dist);
 if(wet>0.0){
  vec2 uv=wetbed_uv(world_p);
  ALBEDO=mix(ALBEDO,scan_sample(wetbed_color,uv,foot),wet);
  float fade=smoothstep(32.0,115.0,dist);
  if(fade<.99){
   vec3 norm=normalize(mix(vec3(0.0,0.0,1.0),wetbed_norm(texture(wetbed_normal,uv).rgb),wet));
   vec2 orm=texture(wetbed_orm,uv).rg;
   NORMAL_MAP=norm*.5+.5;NORMAL_MAP_DEPTH=.75*(1.0-fade);
   AO=mix(1.0,orm.r,wet*.55*(1.0-fade));
   ROUGHNESS=mix(ROUGHNESS,clamp(orm.g,.45,.99),wet*(1.0-fade));
  }
 }
 if(wetbank_surface_review){
  vec2 bank_uv=wetbed_uv(world_p);vec2 bank_dx=dFdx(bank_uv)*foot,bank_dy=dFdy(bank_uv)*foot;
  if(damp>0.){ALBEDO=wetbank_ground_color(ALBEDO,w,damp,bank_uv,bank_dx,bank_dy);ROUGHNESS=mix(ROUGHNESS,max(.58,ROUGHNESS-.13),damp);}
 }

}
