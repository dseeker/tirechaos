shader_type spatial;
render_mode diffuse_lambert,specular_disabled;
#include "res://shaders/irish_field_material_common.gdshaderinc"
#include "res://shaders/irish_field_web_norm.gdshaderinc"
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec4 w=cover_weights(world_p);vec2 p=cover_domain(world_p.xz);
 vec2 a=terrain_uv(p,metric_scale.x,.17),b=terrain_uv(p,metric_scale.y,-.61),c=terrain_uv(p,metric_scale.z,1.17),d=terrain_uv(p,metric_scale.w,-.31);
 float dist=length(VERTEX);
 w=meadow_distance_weights(w,world_p,dist);
 w=meadow_field_weights(w,world_p,dist);
 if(use_highland_light_field)NORMAL=normalize(mat3(VIEW_MATRIX)*cover_light_normal(world_p,world_n,dist));
 float foot=meadow_field_foot(dist);
 ALBEDO=meadow_satellite_macro_grade(scan_color(w,a,b,c,d,foot),world_p,dist,true,w,0.);
 SPECULAR=.20;ROUGHNESS=dot(w,vec4(.87,.90,.93,.84));
 float field_fade=smoothstep(38.0,125.0,dist);
 vec3 dry_norm=vec3(0.,0.,1.);
 vec2 dry_orm=vec2(1.,ROUGHNESS);
 float strength=.75*(1.-field_fade)*meadow_field_normal_gain(w);
 if(!distant_backdrop && field_fade<.99){
  dry_norm=field_dry_normal(w,a,b);dry_orm=field_dry_orm(w,a,b);
  NORMAL_MAP=dry_norm*.5+.5;NORMAL_MAP_DEPTH=strength;
  AO=mix(1.,dry_orm.r,.55*(1.-field_fade));
  ROUGHNESS=mix(clamp(dry_orm.g,.65,.99),ROUGHNESS,field_fade);
 }
}
