shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Full source PBR native path retains 12 material samplers. Color and
// terrain cover are coherent with the lightweight browser material.
uniform sampler2D leaf_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_orm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sparse_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sparse_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sparse_orm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_orm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D short_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D short_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D short_rough:repeat_enable,filter_linear_mipmap_anisotropic;
uniform bool distant_backdrop=false;
uniform float wind_clock=0.0;
varying vec3 world_p;
varying vec3 world_n;
#include "res://shaders/irish_turf_common.gdshaderinc"
#include "res://shaders/irish_source_relief.gdshaderinc"
void vertex(){
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec2 p=world_p.xz;
 vec4 w=turf_weights(p,normalize(world_n));
 float far_detail=smoothstep(18.0,64.0,length(VERTEX));
 vec2 uv=p/1.35;
 mat2 rot=turf_rotation();
 vec2 uv2=rot*uv*.83+vec2(.31,.67);
 vec2 leaf_uv=p/2.0;
 vec2 leaf_uv2=rot*leaf_uv*.88+vec2(.21,.57);
 vec2 sparse_uv=p/2.0+vec2(.28,.11);
 vec2 gravel_uv=p+vec2(.39,.17);
 vec2 du=dFdx(uv),dv=dFdy(uv);
 vec2 du2=dFdx(uv2),dv2=dFdy(uv2);
 vec2 dlu=dFdx(leaf_uv),dlv=dFdy(leaf_uv);
 vec2 dlu2=dFdx(leaf_uv2),dlv2=dFdy(leaf_uv2);
 vec2 dsu=dFdx(sparse_uv),dsv=dFdy(sparse_uv);
 vec2 dgu=dFdx(gravel_uv),dgv=dFdy(gravel_uv);
 // Match the source metric UVs for all albedo, normal and ORM channels.
 float detail=1.0-smoothstep(7.0,36.0,length(VERTEX));
 if(!distant_backdrop && detail>.002){
  vec2 slope=relief_view_slope(world_p,normalize(world_n),CAMERA_POSITION_WORLD)*detail;
  if(w.y>.015){
   leaf_uv=relief_uv(relief_leaf,leaf_uv,dlu,dlv,slope*.042/2.0);
   leaf_uv2=relief_uv(relief_leaf,leaf_uv2,dlu2,dlv2,rot*slope*.042*.88/2.0);
  }
  if(w.z>.015)sparse_uv=relief_uv(relief_sparse,sparse_uv,dsu,dsv,slope*.034/2.0);
  if(w.w>.015)gravel_uv=relief_uv(relief_gravel,gravel_uv,dgu,dgv,slope*.022);
 }
 float blend=turf_detile(p);
 float foot=1.0+2.0*far_detail;
 vec3 grass=mix(textureGrad(short_color,uv,dFdx(uv)*foot,dFdy(uv)*foot).rgb,textureGrad(short_color,uv2,dFdx(uv2)*foot,dFdy(uv2)*foot).rgb,blend);
 grass=mix(grass,textureLod(short_color,uv*.37,7.0).rgb,far_detail*.65);
 vec3 leaf=mix(textureGrad(leaf_color,leaf_uv,dlu,dlv).rgb,textureGrad(leaf_color,leaf_uv2,dlu2,dlv2).rgb,blend);
 vec3 col=mix(grass,leaf,w.y);
 col=mix(col,textureGrad(sparse_color,sparse_uv,dsu,dsv).rgb,w.z);
 col=mix(col,textureGrad(gravel_color,gravel_uv,dgu,dgv).rgb,w.w);
 ALBEDO=turf_grade(col,w.x,false);
 ROUGHNESS=.89;
 SPECULAR=.27;
 if(!distant_backdrop && far_detail<.98){
  vec3 sn1=turf_normal(textureGrad(short_normal,uv,du,dv).rgb);
  vec3 sn2=turf_normal(textureGrad(short_normal,uv2,du2,dv2).rgb);
  sn2.xy=transpose(rot)*sn2.xy;
  vec3 ln1=turf_normal(textureGrad(leaf_normal,leaf_uv,dlu,dlv).rgb);
  vec3 ln2=turf_normal(textureGrad(leaf_normal,leaf_uv2,dlu2,dlv2).rgb);
  ln2.xy=transpose(rot)*ln2.xy;
  vec3 norm=normalize(mix(mix(sn1,sn2,blend),mix(ln1,ln2,blend),w.y));
  vec2 orm=mix(vec2(.98,mix(textureGrad(short_rough,uv,du,dv).r,textureGrad(short_rough,uv2,du2,dv2).r,blend)),mix(textureGrad(leaf_orm,leaf_uv,dlu,dlv).rg,textureGrad(leaf_orm,leaf_uv2,dlu2,dlv2).rg,blend),w.y);
  if(w.z>.003){
   norm=normalize(mix(norm,turf_normal(textureGrad(sparse_normal,sparse_uv,dsu,dsv).rgb),w.z));
   orm=mix(orm,textureGrad(sparse_orm,sparse_uv,dsu,dsv).rg,w.z);
  }
  if(w.w>.005){
   norm=normalize(mix(norm,turf_normal(textureGrad(gravel_normal,gravel_uv,dgu,dgv).rgb),w.w));
   orm=mix(orm,textureGrad(gravel_orm,gravel_uv,dgu,dgv).rg,w.w);
  }
  NORMAL_MAP=norm*.5+.5;
  NORMAL_MAP_DEPTH=(.78+.38*detail*clamp(w.y+w.z+w.w,0.0,1.0))*(1.0-far_detail);
  AO=mix(1.0,orm.r,.58*(1.0-far_detail));
  ROUGHNESS=mix(clamp(orm.g,.72,.99),.89,far_detail);
 }
}
