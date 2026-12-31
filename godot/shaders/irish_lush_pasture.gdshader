shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D leaf_color:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_normal:hint_normal,filter_linear_mipmap_anisotropic;
uniform bool has_normal=true;
uniform vec4 source_tint:source_color=vec4(1.0);
uniform float source_roughness=.85;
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
uniform vec4 tread_history[8]; // x,z, half_width, age weight
uniform vec4 tread_directions[8]; // axle x,z, half contact length, valid
varying float blade_weight;
varying float variation;
float footprint(vec2 p,vec2 axle,float half_width,float half_length){
 vec2 forward=vec2(-axle.y,axle.x);
 float side=abs(dot(p,axle));
 float along=abs(dot(p,forward));
 return (1.0-smoothstep(half_width,half_width+.025,side))*(1.0-smoothstep(half_length,half_length+.035,along));
}
void vertex(){
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 float keep=1.0-smoothstep(lod_near,lod_far,length(CAMERA_POSITION_WORLD.xz-MODEL_MATRIX[3].xz));
 blade_weight=clamp(VERTEX.y/max(height_m,.025),0.0,1.0);
 variation=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(12.32,34.87)))*43758.5453);
 float wind=.66*sin(wp.x*.37+wp.z*.24-wind_clock*1.7)+.23*sin(wp.x*1.2-wp.z*.51-wind_clock*3.2)+.11*sin(wind_clock*5.2+wp.z*1.6);
 vec3 displacement=vec3(.023,0.0,.030)*wind*bend_response*blade_weight*blade_weight;
 float press=0.0;
 if(length(wp.xz-tire_center.xz)<3.8){
  press=footprint(wp.xz-tire_center.xz,tread_axis,tread_half_width,tread_half_length)*supported;
  for(int i=0;i<8;i++){
   vec4 h=tread_history[i];vec4 d=tread_directions[i];
   press=max(press,footprint(wp.xz-h.xy,d.xy,h.z,d.z)*h.w*d.w);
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
 ALBEDO=tex.rgb*source_tint.rgb*mix(.95,1.045,variation);
 ROUGHNESS=source_roughness;
 SPECULAR=.22;
 if(has_normal){NORMAL_MAP=texture(leaf_normal,UV).rgb;NORMAL_MAP_DEPTH=.8;}
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz,.22));
 BACKLIGHT=ALBEDO*vec3(.21,.30,.15)*blade_weight;
}
