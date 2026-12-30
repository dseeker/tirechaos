// Native Irish meadow phase variation. Exact original 2m source PBR scale,
// no new data, geometry, classification, or physics. Every phase uses the
// same world-space cell seed and orientation across color/normal/ORM.
const float MEADOW_PHASE_CELL_M=4.0;
vec2 meadow_phase_domain(vec2 world_xz){
 // Continuous modest warp keeps patch boundaries from becoming a grid.
 return (world_xz+1.1*(vec2(cover_noise(world_xz*.19+5.23),cover_noise(world_xz*.19+17.71))-.5))/MEADOW_PHASE_CELL_M;
}
vec4 meadow_phase_weights(vec2 q){
 vec2 f=fract(q);f=f*f*(3.0-2.0*f);
 // Winner-dominant smooth blend: most of each patch retains an actual
 // source texel, not a blurred average of four unrelated grass samples.
 vec4 w=vec4((1.0-f.x)*(1.0-f.y),f.x*(1.0-f.y),(1.0-f.x)*f.y,f.x*f.y);
 w=pow(w,vec4(3.0));return w/dot(w,vec4(1.0));
}
float meadow_phase_angle(vec2 cell){
 // Quarter turns preserve source metric and texture texel aspect.
 return .17+1.57079632679*floor(4.0*cover_hash(cell+vec2(41.37,17.13)));
}
vec4 meadow_phase_angles(vec2 cell){
 return vec4(meadow_phase_angle(cell),meadow_phase_angle(cell+vec2(1,0)),meadow_phase_angle(cell+vec2(0,1)),meadow_phase_angle(cell+vec2(1,1)));
}
vec2 meadow_phase_offset(vec2 cell){
 return vec2(cover_hash(cell+vec2(91.73,63.17)),cover_hash(cell+vec2(23.61,101.31)));
}
vec3 meadow_phase_sample(sampler2D tex,vec2 p,vec2 dpdx,vec2 dpdy,float metric,vec2 cell,float angle,float foot){
 mat2 r=cover_rotation(angle);
 vec2 uv=r*p/metric+meadow_phase_offset(cell);
 // Derive gradients from continuous source domain only, not a hash/cell
 // discontinuity. Each phase's orientation rotates its own derivatives.
 return textureGrad(tex,uv,r*dpdx*(foot/metric),r*dpdy*(foot/metric)).rgb;
}
vec3 meadow_phase_blend(sampler2D tex,vec2 p,vec2 dpdx,vec2 dpdy,float metric,vec2 cell,vec4 w,vec4 angles,float foot){
 return w.x*meadow_phase_sample(tex,p,dpdx,dpdy,metric,cell,angles.x,foot)
  +w.y*meadow_phase_sample(tex,p,dpdx,dpdy,metric,cell+vec2(1,0),angles.y,foot)
  +w.z*meadow_phase_sample(tex,p,dpdx,dpdy,metric,cell+vec2(0,1),angles.z,foot)
  +w.w*meadow_phase_sample(tex,p,dpdx,dpdy,metric,cell+vec2(1,1),angles.w,foot);
}
