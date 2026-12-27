shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://shaders/highland_regional_scan_common.gdshaderinc"
uniform bool exterior_source_bound_art=true;
uniform sampler2D exterior_habitat_weights:filter_linear_mipmap,repeat_disable;
uniform sampler2D exterior_validity:filter_linear_mipmap,repeat_disable;
uniform vec2 exterior_min;
uniform vec2 exterior_span=vec2(30000.);
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec2 edge=clamp(world_p.xz,source_min,source_min+source_span);
 float out_dist=length(world_p.xz-edge);
 vec3 n=normalize(world_n);
 vec4 w=source_weights(world_p);
 float rock=clamp((1.-smoothstep(.42,.91,n.y))*.86+smoothstep(600.,920.,world_p.y)*.24,0.,.94);
 float heath=(1.-rock)*(.36+.24*scan_noise(world_p.xz*.003));
 float wet=(1.-rock-heath)*.16;
 vec4 far_w=vec4(1.-rock-heath-wet,heath,wet,rock);
 float measured_valid=0.;
 vec2 uv_ext=(world_p.xz-exterior_min)/exterior_span;
 if(all(greaterThanEqual(uv_ext,vec2(0.))) && all(lessThanEqual(uv_ext,vec2(1.)))){
  vec4 measured=texture(exterior_habitat_weights,uv_ext);float known=texture(exterior_validity,uv_ext).r;
  far_w=mix(far_w,measured/max(dot(measured,vec4(1.)),.001),known);measured_valid=known;
 }
 w=mix(w,far_w,smoothstep(0.,260.,out_dist));
 // Use actual exterior normals; the original inner source normal field
 // is valid only on its exact rectangle, not along its clamped border.
 n=normalize(mix(source_legacy_normal(world_p,n,1000.),n,smoothstep(0.,85.,out_dist)));
 if(exterior_source_bound_art){
  // Boundary data belongs only to its measured crop. Never drag a
  // clamped row of ridge, scree or drainage values across many km.
  vec3 actual_n=normalize(world_n);
  float slope=1.-clamp(actual_n.y,0.,1.);
  float cliff=smoothstep(.35,.68,slope);
  float talus=smoothstep(.06,.24,slope)*(1.-smoothstep(.48,.78,slope));
  float exposed=clamp(slope*.75+smoothstep(600.,920.,world_p.y)*.25,0.,1.);
  float wetness=(1.-smoothstep(.10,.36,slope))*(1.-smoothstep(250.,650.,world_p.y));
  // These are broad source-geometry proxies, not observed exterior ecology.
  vec4 exterior_e=vec4(cliff,talus,exposed,actual_n.z*.5+.5);
  vec4 exterior_plant=vec4(0.,far_w.x*measured_valid,talus,wetness);
  vec2 uv=source_uv(world_p.xz);
  float edge_fade=smoothstep(0.,50.,out_dist);
  vec4 e=mix(texture(geom_exposure,uv),exterior_e,edge_fade);
  vec4 plant=mix(texture(plant_likelihood,uv),exterior_plant,edge_fade);
  w=mix(source_weights(world_p),far_w,edge_fade);
  n=normalize(mix(source_legacy_normal(world_p,actual_n,1000.),actual_n,smoothstep(0.,12.,out_dist)));
  vec3 col,arm,delta;float footprint=max(length(dFdx(world_p)),length(dFdy(world_p)));scan_palette(world_p,n,w,e,plant,footprint,col,arm,delta); ALBEDO=col;ROUGHNESS=clamp(arm.g,.35,1.);AO=arm.r;
 }else{
  vec3 col,arm,delta;float footprint=max(length(dFdx(world_p)),length(dFdy(world_p)));scan_palette(world_p,n,w,texture(geom_exposure,source_uv(world_p.xz)),texture(plant_likelihood,source_uv(world_p.xz)),footprint,col,arm,delta);ALBEDO=col;ROUGHNESS=clamp(arm.g,.35,1.);AO=arm.r;
 }
 NORMAL=normalize(mat3(VIEW_MATRIX)*n);METALLIC=0.;SPECULAR=.5;
}
