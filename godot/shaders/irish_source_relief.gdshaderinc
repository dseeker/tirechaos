// Actual source relative height maps for the matching botanical/soil PBR maps.
// No geometry displacement, terrain data writes or shadow-caster changes.
// Heights are unitless scan values; millimetre scales below are authored optical depth.
uniform sampler2D relief_leaf:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief_sparse:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief_gravel:repeat_enable,filter_linear_mipmap_anisotropic;
vec2 relief_view_slope(vec3 p,vec3 n,vec3 camera_position){
 vec3 v=normalize(camera_position-p);
 float facing=max(.22,dot(v,n));
 vec3 tang=v-n*dot(v,n);
 vec2 slope=tang.xz/facing;
 return slope*min(1.0,4.0/max(.001,length(slope)));
}
vec2 relief_uv(sampler2D height_map,vec2 uv,vec2 dx,vec2 dy,vec2 shift){
 // Six bounded steps, centered on the unmodified physical surface. Use
 // explicit derivatives from the original UV; all matching material maps
 // subsequently share the returned coordinates.
 vec2 q=uv+shift*.5;
 vec2 step_uv=shift/6.0;
 float layer=0.0;
 float before=1.0-textureGrad(height_map,q,dx,dy).r;
 float after=before;
 for(int k=0;k<6;k++){
  if(after<=0.0)break;
  before=after;
  q-=step_uv;
  layer+=1.0/6.0;
  after=1.0-textureGrad(height_map,q,dx,dy).r-layer;
 }
 float blend=clamp(after/min(-.0001,after-before),0.0,1.0);
 return q+step_uv*blend;
}
