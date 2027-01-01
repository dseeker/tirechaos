shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://shaders/irish_field_material_common.gdshaderinc"
#include "res://shaders/irish_meadow_wetbed.gdshaderinc"
#include "res://shaders/irish_meadow_bank_surface.gdshaderinc"
#include "res://shaders/irish_turf_relief.gdshaderinc"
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
 vec4 w=cover_weights(world_p);vec4 raw_weights=w;vec2 p=cover_domain(world_p.xz);
 vec2 a=terrain_uv(p,metric_scale.x,.17),b=terrain_uv(p,metric_scale.y,-.61),c=terrain_uv(p,metric_scale.z,1.17),d=terrain_uv(p,metric_scale.w,-.31);
 float dist=length(VERTEX);
 w=meadow_distance_weights(w,world_p,dist);
 w=meadow_field_weights(w,world_p,dist);
 if(use_highland_light_field)NORMAL=normalize(mat3(VIEW_MATRIX)*cover_light_normal(world_p,world_n,dist));
 float wet=wetbed_weight(world_p);
 float damp=wetbank_surface_weight(world_p,wet,dist);
 float wet_fade=smoothstep(32.0,115.0,dist);
 float wet_foot=1.0+8.0*smoothstep(12.0,85.0,dist);
 float fade=mix(smoothstep(38.0,125.0,dist),wet_fade,wet);
 float foot=meadow_field_foot(dist);
 // Keep source derivatives from the undistorted UVs, before any
 // per-pixel height intersection or divergent near-surface branch.
 vec2 adx=dFdx(a),ady=dFdy(a),bdx=dFdx(b),bdy=dFdy(b);
 vec2 ar=a,br=b;
 vec3 view_dir=normalize(INV_VIEW_MATRIX[3].xyz-world_p);
 vec3 geometric_normal=normalize(world_n);
 float view_cos=clamp(dot(view_dir,geometric_normal),0.,1.);
 float relief=irish_turf_relief_amount(world_p,dist,raw_weights,wet,damp,view_cos);
 float short_amount=relief*smoothstep(.01,.08,w.x);
 float dense_amount=relief*smoothstep(.01,.08,w.y);
 if(short_amount>.001){
  vec2 shift=irish_turf_parallax_travel(world_p,p,view_dir,geometric_normal,view_cos,metric_scale.x,.17,irish_short_depth_m*short_amount);
  ar=irish_turf_parallax(irish_short_height,a,shift,adx,ady,view_cos);
 }
 if(dense_amount>.001){
  vec2 shift=irish_turf_parallax_travel(world_p,p,view_dir,geometric_normal,view_cos,metric_scale.y,-.61,irish_dense_depth_m*dense_amount);
  br=irish_turf_parallax(irish_dense_height,b,shift,bdx,bdy,view_cos);
 }
 vec3 color=scan_color(w,a,b,c,d,foot);
 // Only replace the two actual source turf samples; rock/soil/bed and
 // far materials remain on the original shader path.
 if(short_amount>.001)color+=w.x*(textureGrad(color_0,ar,adx*foot,ady*foot).rgb-textureGrad(color_0,a,adx*foot,ady*foot).rgb);
 if(dense_amount>.001)color+=w.y*(textureGrad(color_1,br,bdx*foot,bdy*foot).rgb-textureGrad(color_1,b,bdx*foot,bdy*foot).rgb);
 // Triplanar rock/gravel on steep physical inclines, consistent source scale.
 vec3 n=abs(normalize(world_n));vec3 tr=pow(n,vec3(5));tr/=dot(tr,vec3(1));
 color+=w.w*(scan_sample(color_3,terrain_uv(world_p.zy,metric_scale.w,-.31),foot)*tr.x+scan_sample(color_3,terrain_uv(world_p.xy,metric_scale.w,-.31),foot)*tr.z-scan_sample(color_3,d,foot)*(tr.x+tr.z));
 ALBEDO=meadow_satellite_macro_grade(max(color,vec3(0)),world_p,dist,false,w,wet);
 ALBEDO=meadow_natural_turf_color(ALBEDO,world_p,dist,raw_weights,wet,damp);
 vec2 wetuv=wetbed_uv(world_p);
 if(wet>0.0)ALBEDO=mix(ALBEDO,scan_sample(wetbed_color,wetuv,wet_foot),wet);
 if(wetbank_surface_review){
  vec2 bank_uv=wetbed_uv(world_p);vec2 bank_dx=dFdx(bank_uv)*foot,bank_dy=dFdy(bank_uv)*foot;
  if(damp>0.)ALBEDO=wetbank_ground_color(ALBEDO,w,damp,bank_uv,bank_dx,bank_dy);
 }
 SPECULAR=.22;ROUGHNESS=.88;
 if(!distant_backdrop && fade<.99){
  vec3 n0=texture(normal_0,a).rgb,n1=texture(normal_1,b).rgb;
  vec2 m0=texture(orm_0,a).rg,m1=texture(orm_1,b).rg,m2=texture(orm_2,c).rg,m3=texture(orm_3,d).rg;
  // Same actual height intersection and original UV gradients for every
  // source PBR channel. Preserve the existing normal depth and roughness.
  if(short_amount>.001){n0=textureGrad(normal_0,ar,adx,ady).rgb;m0=textureGrad(orm_0,ar,adx,ady).rg;}
  if(dense_amount>.001){n1=textureGrad(normal_1,br,bdx,bdy).rgb;m1=textureGrad(orm_1,br,bdx,bdy).rg;}
  vec3 norm=normalize(w.x*normal_decode(n0,.17)+w.y*normal_decode(n1,-.61)+w.z*normal_decode(texture(normal_2,c).rgb,1.17)+w.w*normal_decode(texture(normal_3,d).rgb,-.31));
  if(!highland)m0=vec2(1,m0.r);if(highland)m3=vec2(1,m3.r);
  vec2 orm=m0*w.x+m1*w.y+m2*w.z+m3*w.w;
  float rough=clamp(orm.g,.65,.99);
  float strength=.75*(1.0-fade)*(1.0-.65*w.w*(1.0-tr.y))*meadow_field_normal_gain(w);
  if(wet>0.0){
   norm=normalize(mix(norm,wetbed_norm(texture(wetbed_normal,wetuv).rgb),wet));
   vec2 sediment_orm=texture(wetbed_orm,wetuv).rg;
   orm.r=mix(orm.r,sediment_orm.r,wet);
   rough=mix(rough,clamp(sediment_orm.g,.45,.99),wet);
   strength=mix(strength,.75*(1.0-wet_fade),wet);
  }
  NORMAL_MAP=norm*.5+.5;NORMAL_MAP_DEPTH=strength;
  AO=mix(1.0,orm.r,.55*(1.0-fade));ROUGHNESS=mix(rough,.88,fade);
  if(damp>0.)ROUGHNESS=mix(ROUGHNESS,max(.58,ROUGHNESS-.13),damp*(1.-fade));
 }
}
