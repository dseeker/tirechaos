shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://shaders/highland_observed_habitat_common.gdshaderinc"
uniform sampler2D grass_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D heath_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wet_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D mossy_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scree_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_orm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D heath_orm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wet_orm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D mossy_orm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scree_orm:repeat_enable,filter_linear_mipmap_anisotropic;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
vec2 survey_slope(sampler2D m,vec2 u,float a){return transpose(survey_rotation(a))*(texture(m,u).rg*2.-1.);}
void fragment(){
 float dist=length(VERTEX);vec4 w=survey_weights(world_p);vec3 n=survey_normal(world_p,world_n,dist);
 ALBEDO=survey_color(world_p,n,w,dist,false);
 ROUGHNESS=dot(w,vec4(.85,.90,.76,.87));SPECULAR=.20;
 float fade=smoothstep(24.,115.,dist);
 if(!distant_backdrop && fade<.99){
  vec2 p=survey_domain(world_p.xz);
  vec2 g=survey_tile(p,2.,.17),h=survey_tile(p,2.,-.61),s=survey_tile(p,1.5,.51),wet=survey_tile(p,1.3,-.31);
  vec3 tr=pow(abs(n),vec3(5));tr/=max(dot(tr,vec3(1)),.0001);
  vec2 mx=survey_tile(world_p.zy,3.,.27),my=survey_tile(p,3.,.27),mz=survey_tile(world_p.xy,3.,.27);
  vec2 px=survey_slope(mossy_normal,mx,.27),py=survey_slope(mossy_normal,my,.27),pz=survey_slope(mossy_normal,mz,.27);
  vec2 ground_slope=w.x*survey_slope(grass_normal,g,.17)+w.y*survey_slope(heath_normal,h,-.61)+w.z*survey_slope(wet_normal,wet,-.31)+w.w*.35*survey_slope(scree_normal,s,.51);
  vec3 delta=vec3(ground_slope.x,0.,-ground_slope.y)*max(.25,n.y)+w.w*.65*(tr.x*vec3(0.,-px.y,px.x)+tr.y*vec3(py.x,0.,-py.y)+tr.z*vec3(pz.x,-pz.y,0.));
  delta-=n*dot(n,delta);n=normalize(n+delta*.75*(1.-fade));
  vec2 wm=texture(wet_orm,wet).rg,hm=texture(heath_orm,h).rg,rm=texture(mossy_orm,my).rg;
  float rough=w.x*texture(grass_orm,g).r+w.y*hm.g+w.z*wm.g+w.w*mix(rm.g,texture(scree_orm,s).r,.35);
  AO=mix(1.,w.x+w.y*hm.r+w.z*wm.r+w.w*rm.r,.60*(1.-fade));
  ROUGHNESS=mix(clamp(rough,.60,.99),ROUGHNESS,fade);
 }
 NORMAL=normalize(mat3(VIEW_MATRIX)*n);
}
