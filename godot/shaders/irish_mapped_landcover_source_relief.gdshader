shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://shaders/regional_landcover_common.gdshaderinc"
#include "res://shaders/irish_source_relief.gdshaderinc"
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
 vec2 da=dFdx(a),ea=dFdy(a),db=dFdx(b),eb=dFdy(b),dc=dFdx(c),ec=dFdy(c),dd=dFdx(d),ed=dFdy(d);
 float detail=1.0-smoothstep(7.0,36.0,dist);
 if(!distant_backdrop && !highland && detail>.002){
  vec2 slope=relief_view_slope(world_p,normalize(world_n),CAMERA_POSITION_WORLD)*detail;
  if(w.y>.015)b=relief_uv(relief_leaf,b,db,eb,cover_rotation(-.61)*slope*.042/metric_scale.y);
  if(w.z>.015)c=relief_uv(relief_sparse,c,dc,ec,cover_rotation(1.17)*slope*.034/metric_scale.z);
  if(w.w>.015)d=relief_uv(relief_gravel,d,dd,ed,cover_rotation(-.31)*slope*.022/metric_scale.w);
 }
 if(use_highland_light_field)NORMAL=normalize(mat3(VIEW_MATRIX)*cover_light_normal(world_p,world_n,dist));
 float fade=smoothstep(32.0,115.0,dist);
 float foot=1.0+8.0*smoothstep(12.0,85.0,dist);
 vec3 color=textureGrad(color_0,a,da*foot,ea*foot).rgb*w.x+textureGrad(color_1,b,db*foot,eb*foot).rgb*w.y+textureGrad(color_2,c,dc*foot,ec*foot).rgb*w.z+textureGrad(color_3,d,dd*foot,ed*foot).rgb*w.w;
 // Triplanar rock/gravel on steep physical inclines, consistent source scale.
 vec3 n=abs(normalize(world_n));vec3 tr=pow(n,vec3(5));tr/=dot(tr,vec3(1));
 color+=w.w*(scan_sample(color_3,terrain_uv(world_p.zy,metric_scale.w,-.31),foot)*tr.x+scan_sample(color_3,terrain_uv(world_p.xy,metric_scale.w,-.31),foot)*tr.z-textureGrad(color_3,d,dd*foot,ed*foot).rgb*(tr.x+tr.z));
 ALBEDO=macro_grade(max(color,vec3(0)),world_p,dist,false);
 SPECULAR=.22;ROUGHNESS=.88;
 if(!distant_backdrop && fade<.99){
  vec3 norm=normalize(w.x*normal_decode(textureGrad(normal_0,a,da,ea).rgb,.17)+w.y*normal_decode(textureGrad(normal_1,b,db,eb).rgb,-.61)+w.z*normal_decode(textureGrad(normal_2,c,dc,ec).rgb,1.17)+w.w*normal_decode(textureGrad(normal_3,d,dd,ed).rgb,-.31));
  vec2 m0=textureGrad(orm_0,a,da,ea).rg,m1=textureGrad(orm_1,b,db,eb).rg,m2=textureGrad(orm_2,c,dc,ec).rg,m3=textureGrad(orm_3,d,dd,ed).rg;
  if(!highland)m0=vec2(1,m0.r);if(highland)m3=vec2(1,m3.r);
  vec2 orm=m0*w.x+m1*w.y+m2*w.z+m3*w.w;
  NORMAL_MAP=norm*.5+.5;NORMAL_MAP_DEPTH=(.75+.38*detail*clamp(w.y+w.z+w.w,0.0,1.0))*(1.0-fade)*(1.0-.65*w.w*(1.0-tr.y));
  AO=mix(1.0,orm.r,.55*(1.0-fade));ROUGHNESS=mix(clamp(orm.g,.65,.99),.88,fade);
 }
}
