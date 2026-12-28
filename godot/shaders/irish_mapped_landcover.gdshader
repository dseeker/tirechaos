shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://shaders/regional_landcover_common.gdshaderinc"
#include "res://shaders/irish_mapped_cover.gdshaderinc"
uniform sampler2D normal_0:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_1:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_2:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_3:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_0:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_1:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_2:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_3:repeat_enable,filter_linear_mipmap_anisotropic;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
vec3 normal_decode(vec3 p,float angle){vec2 xy=transpose(cover_rotation(angle))*(p.xy*2.0-1.0);xy*=min(1.0,.999/max(length(xy),.001));return vec3(xy,sqrt(max(.001,1.0-dot(xy,xy))));}
void fragment(){
 vec4 w=mapped_cover_weights(world_p);vec2 p=cover_domain(world_p.xz);
 vec2 a=terrain_uv(p,metric_scale.x,.17),b=terrain_uv(p,metric_scale.y,-.61),c=terrain_uv(p,metric_scale.z,1.17),d=terrain_uv(p,metric_scale.w,-.31);
 float dist=length(VERTEX);
 if(use_highland_light_field)NORMAL=normalize(mat3(VIEW_MATRIX)*cover_light_normal(world_p,world_n,dist));
 float fade=smoothstep(32.0,115.0,dist);
 float foot=1.0+8.0*smoothstep(12.0,85.0,dist);
 vec3 color=scan_color(w,a,b,c,d,foot);
 // Triplanar rock/gravel on steep physical inclines, consistent source scale.
 vec3 n=abs(normalize(world_n));vec3 tr=pow(n,vec3(5));tr/=dot(tr,vec3(1));
 color+=w.w*(scan_sample(color_3,terrain_uv(world_p.zy,metric_scale.w,-.31),foot)*tr.x+scan_sample(color_3,terrain_uv(world_p.xy,metric_scale.w,-.31),foot)*tr.z-scan_sample(color_3,d,foot)*(tr.x+tr.z));
 color=meadow_turf_color_blend(color,p,w,dist);
 float contact=meadow_contact_amount(world_p,dist);
 if(meadow_contact_leaf_preserve)color=meadow_contact_preserve_color(color,c,foot,contact,w);
 else color=meadow_contact_color(color,c,foot,contact);
 ALBEDO=macro_grade(max(color,vec3(0)),world_p,dist,false);
 SPECULAR=.22;ROUGHNESS=.88;
 if(!distant_backdrop && fade<.99){
  vec3 sparse_norm=normal_decode(texture(normal_2,c).rgb,1.17);
  vec3 norm=normalize(w.x*normal_decode(texture(normal_0,a).rgb,.17)+w.y*normal_decode(texture(normal_1,b).rgb,-.61)+w.z*sparse_norm+w.w*normal_decode(texture(normal_3,d).rgb,-.31));
  float turf=meadow_turf_weight(w,dist);
  if(turf>.001)norm=normalize(mix(norm,meadow_turf_normal_decode(p),turf));
  if(contact>.001){
   if(meadow_contact_leaf_preserve)norm=meadow_contact_preserve_normal(norm,sparse_norm,w,contact);
   else norm=normalize(mix(norm,vec3(0,0,1),contact*.82));
  }
  vec2 m0=texture(orm_0,a).rg,m1=texture(orm_1,b).rg,m2=texture(orm_2,c).rg,m3=texture(orm_3,d).rg;
  if(!highland)m0=vec2(1,m0.r);if(highland)m3=vec2(1,m3.r);
  vec2 orm=m0*w.x+m1*w.y+m2*w.z+m3*w.w;
  NORMAL_MAP=norm*.5+.5;NORMAL_MAP_DEPTH=.75*(1.0-fade)*(1.0-.65*w.w*(1.0-tr.y));
  AO=mix(1.0,orm.r,.55*(1.0-fade));ROUGHNESS=mix(clamp(orm.g,.65,.99),.88,fade);
 }
}
