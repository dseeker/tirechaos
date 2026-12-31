shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D leaf_color:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_normal:hint_normal,filter_linear_mipmap_anisotropic;
uniform bool has_normal=true;
uniform vec4 source_tint:source_color=vec4(1.0);
uniform float source_roughness=.85;
// Actual short-grass and Grass001 source scans already used by the world.
uniform sampler2D ground_short:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D ground_lush:source_color,filter_linear_mipmap_anisotropic;
uniform float ground_blend=.56;
uniform float ground_mix=.46;
uniform float normal_up=.82;
uniform float normal_strength=.34;
uniform float height_m=.12;
uniform float wind_clock=0.0;
uniform float bend_response=.6;
uniform float lod_near=12.0;
uniform float lod_far=18.0;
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
varying vec2 world_xz;
varying float lod_keep;
mat2 grass_rotation(float angle){return mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));}
float grass_hash(vec2 p){return fract(sin(dot(p,vec2(123.31,251.17)))*43758.5453);}
float grass_noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(grass_hash(i),grass_hash(i+vec2(1,0)),f.x),mix(grass_hash(i+vec2(0,1)),grass_hash(i+vec2(1,1)),f.x),f.y);}
vec3 ground_sample(vec2 p){p+=2.6*(vec2(grass_noise(p*.12),grass_noise(p*.12+19.7))-.5);vec3 short_color=texture(ground_short,grass_rotation(.17)*p/1.35).rgb;vec3 lush_color=texture(ground_lush,grass_rotation(-.61)*p/1.4).rgb;return mix(short_color,lush_color,ground_mix);}
float footprint(vec2 p,vec2 axle,float half_width,float half_length){
 vec2 forward=vec2(-axle.y,axle.x);
 float side=abs(dot(p,axle));
 float along=abs(dot(p,forward));
 return (1.0-smoothstep(half_width,half_width+.025,side))*(1.0-smoothstep(half_length,half_length+.035,along));
}
void vertex(){
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 float keep=1.0-smoothstep(lod_near,lod_far,length(CAMERA_POSITION_WORLD.xz-MODEL_MATRIX[3].xz));
 lod_keep=keep;world_xz=wp.xz;
 blade_weight=clamp(VERTEX.y/max(height_m,.025),0.0,1.0);
 variation=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(12.32,34.87)))*43758.5453);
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
 VERTEX+=inverse(mat3(MODEL_MATRIX))*displacement*(1.0-press);
 VERTEX.y*=mix(1.0,.12,clamp(press,0.0,1.0)*blade_weight);
 // Distance rolls blade height down into underlying source terrain, never
 // horizontal shrink/gaps or temporal dither. Near tire footprint stays solid.
 VERTEX.y=VERTEX.y*keep-.012*(1.0-keep);
}
void fragment(){
 vec4 tex=texture(leaf_color,UV);
 ALPHA=tex.a*source_tint.a;
 ALPHA_SCISSOR_THRESHOLD=.5;
 vec3 leaf=tex.rgb*source_tint.rgb*mix(.975,1.025,variation);
 vec3 match_ground=ground_sample(world_xz);
 // Preserve actual source color while matching its root to the two exact
 // world PBR scans. LOD fade also converges to the real underlying colors.
 float calibrated=clamp(ground_blend*(.88-.36*blade_weight)+(1.0-lod_keep)*ground_blend*.45,0.0,.90);
 ALBEDO=mix(leaf,match_ground,calibrated);
 ROUGHNESS=source_roughness;
 SPECULAR=.22;
 if(has_normal){NORMAL_MAP=texture(leaf_normal,UV).rgb;NORMAL_MAP_DEPTH=normal_strength;}
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz,normal_up));
 BACKLIGHT=ALBEDO*vec3(.18,.24,.14)*blade_weight;
}
