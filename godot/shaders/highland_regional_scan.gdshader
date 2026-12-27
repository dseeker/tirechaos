shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://shaders/highland_regional_scan_common.gdshaderinc"
uniform bool measured_cliff_normals=false;
uniform bool highland_clip_enabled=false;
uniform vec4 highland_visual_extent;
uniform vec4 highland_contact_bounds;
uniform sampler2D highland_tile_eligibility:filter_nearest,repeat_disable;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 if(highland_clip_enabled&&all(greaterThanEqual(world_p.xz,highland_visual_extent.xy))&&all(lessThan(world_p.xz,highland_visual_extent.zw))){
  vec2 tile_grid=(world_p.xz-highland_visual_extent.xy)/160.;ivec2 tile_index=ivec2(floor(tile_grid));vec2 local=fract(tile_grid)*160.;
  float mesh_edge=min(min(local.x,160.-local.x),min(local.y,160.-local.y));
  vec2 center=highland_visual_extent.xy+(vec2(tile_index)+.5)*160.;
  if(mesh_edge>=.05&&texelFetch(highland_tile_eligibility,tile_index,0).r>.5&&!(all(greaterThanEqual(center,highland_contact_bounds.xy))&&all(lessThan(center,highland_contact_bounds.zw))))discard;
 }
 vec3 legacy=source_legacy_normal(world_p,world_n,length(VERTEX));
 vec2 tile=mod(world_p.xz-vec2(-1280.,-1600.),160.);float edge=min(min(tile.x,160.-tile.x),min(tile.y,160.-tile.y));
 float measured_mix=(measured_cliff_normals&&!distant_backdrop)?smoothstep(0.,4.,edge):0.;
 vec3 n=normalize(mix(legacy,world_n,measured_mix));float footprint=max(length(dFdx(world_p)),length(dFdy(world_p)));
 vec3 col,arm,delta;scan_palette(world_p,n,source_weights(world_p),texture(geom_exposure,source_uv(world_p.xz)),texture(plant_likelihood,source_uv(world_p.xz)),footprint,col,arm,delta);
 ALBEDO=col;ROUGHNESS=clamp(arm.g,.35,1.);METALLIC=0.;SPECULAR=.5;AO=arm.r;NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(n+delta));
}
