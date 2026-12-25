shader_type spatial;
render_mode diffuse_lambert,specular_disabled;
// Web budget: exactly the previous five live texture samplers.
// Same source scans and macro masks as desktop; no extra texture assets.
uniform sampler2D leaf_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sparse_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D short_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D short_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform float wind_clock=0.0;
uniform bool distant_backdrop=false;
varying vec3 world_p;
varying vec3 world_n;
#include "res://shaders/irish_turf_common.gdshaderinc"
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec2 p=world_p.xz;
 vec4 w=turf_weights(p,normalize(world_n));
 float far_detail=smoothstep(12.0,48.0,length(VERTEX));
 // Real short grass scan in two rotated, independently offset world-space
 // domains. Mip derivative widening at distance trades repeated rows for
 // stable coarse turf color, not a discontinuous painted horizon.
 vec2 uv=p/1.35;
 mat2 rot=turf_rotation();
 vec2 uv2=rot*uv*.83+vec2(.31,.67);
 float blend=turf_detile(p);
 vec2 du=dFdx(uv),dv=dFdy(uv),du2=dFdx(uv2),dv2=dFdy(uv2);
 float foot=1.0+2.0*far_detail;
 vec3 grass=mix(textureGrad(short_color,uv,dFdx(uv)*foot,dFdy(uv)*foot).rgb,textureGrad(short_color,uv2,dFdx(uv2)*foot,dFdy(uv2)*foot).rgb,blend);
 grass=mix(grass,textureLod(short_color,uv*.37,7.0).rgb,far_detail*.80);
 vec2 leaf_uv=p/2.0;
 vec3 leaf=mix(texture(leaf_color,leaf_uv).rgb,texture(leaf_color,rot*leaf_uv*.88+vec2(.21,.57)).rgb,blend);
 vec3 col=mix(grass,leaf,w.y);
 col=mix(col,texture(sparse_color,p/2.0+vec2(.28,.11)).rgb,w.z);
 col=mix(col,texture(gravel_color,p+vec2(.39,.17)).rgb,w.w);
 ALBEDO=turf_grade(col,w.x,true);
 if(!distant_backdrop && far_detail<.98){
  vec3 n1=turf_normal(textureGrad(short_normal,uv,du,dv).rgb);
  vec3 n2=turf_normal(textureGrad(short_normal,uv2,du2,dv2).rgb);
  n2.xy=transpose(rot)*n2.xy;
  vec3 nr=normalize(mix(n1,n2,blend));
  NORMAL_MAP=nr*.5+.5;
  NORMAL_MAP_DEPTH=mix(.25,0.0,far_detail)*(1.0-w.w);
 }
 ROUGHNESS=.89;
 AO=mix(.90,1.0,w.x);
}
