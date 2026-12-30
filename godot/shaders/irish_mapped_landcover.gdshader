shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://shaders/regional_landcover_common.gdshaderinc"
#include "res://shaders/irish_mapped_cover.gdshaderinc"
#include "res://shaders/regional_meadow_phase.gdshaderinc"
uniform bool use_meadow_phase_blend=false;
uniform sampler2D normal_0:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_1:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_2:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_3:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
// True only for exact Tevy class-zero full ORM; original grayscale roughness remains the OFF path.
uniform bool turf_source_orm=false;
uniform sampler2D orm_0:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_1:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_2:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_3:repeat_enable,filter_linear_mipmap_anisotropic;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
vec3 normal_decode(vec3 p,float angle){vec2 xy=transpose(cover_rotation(angle))*(p.xy*2.0-1.0);xy*=min(1.0,.999/max(length(xy),.001));return vec3(xy,sqrt(max(.001,1.0-dot(xy,xy))));}
vec3 meadow_phase_normal(vec2 p,vec2 dpdx,vec2 dpdy,vec2 cell,vec4 weights,vec4 angles){
 // Rotate every actual GL normal's XY back from its sample orientation
 // before blending; AO/roughness use the exact same cells and weights.
 return normalize(weights.x*normal_decode(meadow_phase_sample(normal_0,p,dpdx,dpdy,metric_scale.x,cell,angles.x,1.0),angles.x)
  +weights.y*normal_decode(meadow_phase_sample(normal_0,p,dpdx,dpdy,metric_scale.x,cell+vec2(1,0),angles.y,1.0),angles.y)
  +weights.z*normal_decode(meadow_phase_sample(normal_0,p,dpdx,dpdy,metric_scale.x,cell+vec2(0,1),angles.z,1.0),angles.z)
  +weights.w*normal_decode(meadow_phase_sample(normal_0,p,dpdx,dpdy,metric_scale.x,cell+vec2(1,1),angles.w,1.0),angles.w));
}
void fragment(){
 vec4 w=mapped_cover_weights(world_p);vec2 p=cover_domain(world_p.xz);
 vec2 a=terrain_uv(p,metric_scale.x,.17),b=terrain_uv(p,metric_scale.y,-.61),c=terrain_uv(p,metric_scale.z,1.17),d=terrain_uv(p,metric_scale.w,-.31);
 float dist=length(VERTEX);
 if(use_highland_light_field)NORMAL=normalize(mat3(VIEW_MATRIX)*cover_light_normal(world_p,world_n,dist));
 float fade=smoothstep(32.0,115.0,dist);
 float foot=1.0+8.0*smoothstep(12.0,85.0,dist);
 vec3 color;
 vec2 cell=vec2(0);vec4 phase_weights=vec4(1,0,0,0),phase_angles=vec4(.17);
 // Keep the original one-phase branch byte-for-byte in meaning.
 // The positive profile is restricted to actual native Tevy class zero.
 bool phase_enabled=use_meadow_phase_blend && turf_source_orm && !highland;
 vec2 dpx=dFdx(p),dpy=dFdy(p);
 if(phase_enabled){
  vec2 q=meadow_phase_domain(world_p.xz);cell=floor(q);phase_weights=meadow_phase_weights(q);phase_angles=meadow_phase_angles(cell);
  color=meadow_phase_blend(color_0,p,dpx,dpy,metric_scale.x,cell,phase_weights,phase_angles,foot)*w.x
   +scan_sample(color_1,b,foot)*w.y+scan_sample(color_2,c,foot)*w.z+scan_sample(color_3,d,foot)*w.w;
 }else{
  color=scan_color(w,a,b,c,d,foot);
 }
 // Triplanar rock/gravel on steep physical inclines, consistent source scale.
 vec3 n=abs(normalize(world_n));vec3 tr=pow(n,vec3(5));tr/=dot(tr,vec3(1));
 color+=w.w*(scan_sample(color_3,terrain_uv(world_p.zy,metric_scale.w,-.31),foot)*tr.x+scan_sample(color_3,terrain_uv(world_p.xy,metric_scale.w,-.31),foot)*tr.z-scan_sample(color_3,d,foot)*(tr.x+tr.z));
 ALBEDO=macro_grade(max(color,vec3(0)),world_p,dist,false);
 SPECULAR=.22;ROUGHNESS=.88;
 if(!distant_backdrop && fade<.99){
  vec3 n0;
  vec2 m0;
  if(phase_enabled){
   n0=meadow_phase_normal(p,dpx,dpy,cell,phase_weights,phase_angles);
   m0=meadow_phase_blend(orm_0,p,dpx,dpy,metric_scale.x,cell,phase_weights,phase_angles,1.0).rg;
  }else{
   n0=normal_decode(texture(normal_0,a).rgb,.17);
   m0=texture(orm_0,a).rg;
  }
  vec3 norm=normalize(w.x*n0+w.y*normal_decode(texture(normal_1,b).rgb,-.61)+w.z*normal_decode(texture(normal_2,c).rgb,1.17)+w.w*normal_decode(texture(normal_3,d).rgb,-.31));
  vec2 m1=texture(orm_1,b).rg,m2=texture(orm_2,c).rg,m3=texture(orm_3,d).rg;
  if(!highland && !turf_source_orm)m0=vec2(1,m0.r);if(highland)m3=vec2(1,m3.r);
  vec2 orm=m0*w.x+m1*w.y+m2*w.z+m3*w.w;
  NORMAL_MAP=norm*.5+.5;NORMAL_MAP_DEPTH=.75*(1.0-fade)*(1.0-.65*w.w*(1.0-tr.y));
  AO=mix(1.0,orm.r,.55*(1.0-fade));ROUGHNESS=mix(clamp(orm.g,.65,.99),.88,fade);
 }
}
