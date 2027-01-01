// Actual provider displacement maps, linear data and exact source UVs.
// Native Forward+ only. No vertex deformation, heightfield, collision,
// scoring, wet substrate, or source texture frequency change.
uniform bool irish_turf_relief_enabled=false;
uniform sampler2D irish_short_height:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D irish_dense_height:repeat_enable,filter_linear_mipmap_anisotropic;
uniform float irish_short_depth_m=.025;
uniform float irish_dense_depth_m=.035;
float irish_turf_relief_amount(vec3 p,float d,vec4 raw_weights,float wet,float damp,float view_cos){
 if(!irish_turf_relief_enabled || distant_backdrop || wet>0. || damp>0.)return 0.;
 vec2 outside=max(max(irish_meadow_min-p.xz,p.xz-(irish_meadow_min+irish_meadow_span)),vec2(0.));
 if(length(outside)>0.)return 0.;
 float field=dot(meadow_field_sample(p).rgb,vec3(1.));
 float physical_dry=smoothstep(.95,.995,field)*(1.-smoothstep(.003,.025,raw_weights.z+raw_weights.w));
 // Close skate camera only; continuous distance, grazing and material
 // transitions. No unstable parallax at near-tangent view directions.
 float near_fade=1.-smoothstep(8.,16.,d);
 float angle=smoothstep(.12,.25,view_cos)*(1.-smoothstep(.88,.995,view_cos));
 return physical_dry*near_fade*angle;
}
vec2 irish_turf_parallax_travel(vec3 world_pos,vec2 base_domain,vec3 view_dir,vec3 world_normal,float view_cos,float metric,float rotation,float depth_m){
 vec3 along=view_dir-world_normal*view_cos;
 vec2 slope=along.xz/max(.18,view_cos);
 slope*=min(1.,3./max(.001,length(slope)));
 // The source height, color, normal and ORM start from the identical
 // warped/rotated world UV. Moving into the layer follows the real view
 // ray, with the same locally evaluated world-to-source warp.
 vec2 shifted=cover_domain(world_pos.xz-slope*depth_m)-base_domain;
 return terrain_uv(shifted,metric,rotation);
}
vec2 irish_turf_parallax(sampler2D height_source,vec2 uv,vec2 travel,vec2 source_dx,vec2 source_dy,float view_cos){
 // Explicit original gradients in every step preserve source mip level
 // even across ray-intersection or step-count discontinuities.
 int steps=int(mix(16.,8.,smoothstep(.22,.90,view_cos))+.5);
 float dt=1./float(steps);
 vec2 prev_uv=uv;
 float prev_error=1.-textureGrad(height_source,uv,source_dx,source_dy).r;
 if(prev_error<=.0001)return uv;
 for(int i=1;i<=16;i++){
  if(i>steps)break;
  float depth=min(1.,float(i)*dt);
  vec2 q=uv+travel*depth;
  // Provider displacement white is high, so depth below top is 1-h.
  float error=1.-textureGrad(height_source,q,source_dx,source_dy).r-depth;
  if(error<=0.){
   float t=clamp(prev_error/max(.0001,prev_error-error),0.,1.);
   return mix(prev_uv,q,t);
  }
  prev_uv=q;prev_error=error;
 }
 return uv+travel;
}
