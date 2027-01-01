shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D leaf_color:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_normal:hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D canopy_color:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D canopy_normal:hint_normal,filter_linear_mipmap_anisotropic;
uniform bool canopy_mid_tread_residual=false;
uniform bool has_normal=true;
uniform vec4 source_tint:source_color=vec4(1.0);
uniform float source_roughness=.85;
uniform float height_m=.12;
uniform float wind_clock=0.0;
uniform float bend_response=.6;
uniform float lod_near=12.0;
uniform float lod_far=18.0;
uniform float begin_near=0.0;
uniform float begin_far=0.0;
uniform vec3 tire_center=vec3(-999.0);
uniform vec2 tread_axis=vec2(0.0,1.0);
uniform float tread_half_width=.025;
uniform float tread_half_length=.08;
uniform float supported=0.0;
uniform vec4 tread_history[24]; // segment endpoints x,z,x,z
uniform vec4 tread_directions[24]; // measured width, age weight, unused, valid
uniform vec4 tread_bounds=vec4(-999.0);
varying float blade_weight;
varying float variation;
varying float canopy_card;
varying vec2 canopy_tile_origin;
varying vec2 canopy_source_world_xz;
varying float canopy_vertex_press;
float footprint(vec2 p,vec2 axle,float half_width,float half_length){
 vec2 forward=vec2(-axle.y,axle.x);
 float side=abs(dot(p,axle));
 float along=abs(dot(p,forward));
 return (1.0-smoothstep(half_width,half_width+.025,side))*(1.0-smoothstep(half_length,half_length+.035,along));
}
// Same actual supported contact field as original vertex pressure. Only
// a distant source card needs residual silhouette compression if its two
// triangles cannot sample a narrow supported tread at every source point.
float canopy_measured_press(vec2 p){
 float press=0.0;
 if(length(p-tire_center.xz)<4.0){
  press=footprint(p-tire_center.xz,tread_axis,tread_half_width,tread_half_length)*supported;
 }
 if(all(greaterThanEqual(p,tread_bounds.xy))&&all(lessThanEqual(p,tread_bounds.zw))){
  for(int i=0;i<24;i++){
   vec4 h=tread_history[i];vec4 d=tread_directions[i];
   vec2 segment=h.zw-h.xy;
   float t=clamp(dot(p-h.xy,segment)/max(dot(segment,segment),.00001),0.0,1.0);
   float path_distance=length(p-(h.xy+t*segment));
   press=max(press,(1.0-smoothstep(d.x,d.x+.025,path_distance))*d.y*d.w);
  }
 }
 return press;
}
void vertex(){
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 float camera_distance=length(CAMERA_POSITION_WORLD.xz-MODEL_MATRIX[3].xz);
 float keep=1.0-smoothstep(lod_near,lod_far,camera_distance);
 if(begin_far>begin_near){keep*=smoothstep(begin_near,begin_far,camera_distance);}
 blade_weight=clamp(VERTEX.y/max(height_m,.025),0.0,1.0);
 variation=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(12.32,34.87)))*43758.5453);
 canopy_card=COLOR.r;
 float tile=mod(floor(COLOR.g*3.0+.5)+floor(variation*4.0),4.0);
 canopy_tile_origin=(vec2(mod(tile,2.0),floor(tile*.5))*512.0+vec2(16.0,76.0))/1024.0;
 canopy_source_world_xz=wp.xz;
 float wind=.66*sin(wp.x*.37+wp.z*.24-wind_clock*1.7)+.23*sin(wp.x*1.2-wp.z*.51-wind_clock*3.2)+.11*sin(wind_clock*5.2+wp.z*1.6);
 vec3 displacement=vec3(.023,0.0,.030)*wind*bend_response*blade_weight*blade_weight;
 float press=0.0;
 if(length(wp.xz-tire_center.xz)<4.0){
  press=footprint(wp.xz-tire_center.xz,tread_axis,tread_half_width,tread_half_length)*supported;
 }
 if(all(greaterThanEqual(wp.xz,tread_bounds.xy))&&all(lessThanEqual(wp.xz,tread_bounds.zw))){
  for(int i=0;i<24;i++){
   vec4 h=tread_history[i];vec4 d=tread_directions[i];
   vec2 segment=h.zw-h.xy;
   float t=clamp(dot(wp.xz-h.xy,segment)/max(dot(segment,segment),.00001),0.0,1.0);
   float path_distance=length(wp.xz-(h.xy+t*segment));
   press=max(press,(1.0-smoothstep(d.x,d.x+.025,path_distance))*d.y*d.w);
  }
 }
 canopy_vertex_press=press;
 VERTEX+=inverse(mat3(MODEL_MATRIX))*displacement*(1.0-press);
 VERTEX.y*=mix(1.0,.12,clamp(press,0.0,1.0)*blade_weight);
 // Distance rolls blade height down into underlying source terrain, never
 // horizontal shrink/gaps or temporal dither. Near tire footprint stays solid.
 VERTEX.y=VERTEX.y*keep-.012*(1.0-keep);
}
void fragment(){
 vec2 source_uv=UV;float residual_coverage=1.0;
 if(canopy_card>.5 && canopy_mid_tread_residual){
  float actual_press=clamp(canopy_measured_press(canopy_source_world_xz),0.0,1.0);
  float applied=mix(1.0,.12,clamp(canopy_vertex_press,0.0,1.0)*blade_weight);
  float desired=mix(1.0,.12,actual_press*blade_weight);
  float extra=clamp(desired/max(applied,.12),.12,1.0);
  float t=1.0-UV.y;
  // Same actual source support, distant silhouette approximation only.
  // Never create a press from camera, alpha, color, or arbitrary route.
  residual_coverage=float(t<=extra);
  source_uv.y=1.0-clamp(t/max(extra,.12),0.0,1.0);
 }
 vec2 card_uv=canopy_tile_origin+source_uv*vec2(480.0,360.0)/1024.0;
 vec4 tex=canopy_card>.5?texture(canopy_color,card_uv):texture(leaf_color,UV);
 ALPHA=tex.a*source_tint.a*residual_coverage;
 ALPHA_SCISSOR_THRESHOLD=.5;
 ALBEDO=tex.rgb*source_tint.rgb*mix(.92,1.08,variation);
 ROUGHNESS=source_roughness;
 SPECULAR=.16;
 if(has_normal){NORMAL_MAP=canopy_card>.5?texture(canopy_normal,card_uv).rgb:texture(leaf_normal,UV).rgb;NORMAL_MAP_DEPTH=.42;}
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz,.22));
 BACKLIGHT=ALBEDO*vec3(.16,.18,.12)*blade_weight;
}
