shader_type spatial;
render_mode cull_disabled,diffuse_lambert,specular_disabled;
uniform sampler2D plant_color: source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D plant_normal: hint_normal,filter_linear_mipmap_anisotropic;
uniform bool use_normal=false;
uniform float height_m=.3;
uniform float wind_response=.7;
uniform float clock=0.0;
uniform vec3 tire_position=vec3(-999.0);
uniform float tire_motion=0.0;
uniform float base_dark=.82;
uniform float alpha_cutoff=.34;
uniform float leaf_gain=1.2;
uniform float leaf_backlight=.10;
varying float blade_weight;
varying vec3 variation;
uniform bool stable_stream=false;
uniform vec3 stream_camera=vec3(0.0);
uniform vec2 core_fade=vec2(58.0,78.0);
uniform vec2 detail_fade=vec2(18.0,30.0);
uniform vec2 close_fade=vec2(9.0,17.0);
varying float plant_coverage;
#include "res://shaders/solver_grass_tread_lookup.gdshaderinc"
void vertex(){
 vec3 origin=MODEL_MATRIX[3].xyz;
 blade_weight=clamp(VERTEX.y/max(height_m,.025),0.0,1.0);
 variation=INSTANCE_CUSTOM.rgb;
 plant_coverage=1.0;
 if(stable_stream){
  // Stable per-root layer and camera-space distance in world metres. The
  // same visual-camera uniform is used by depth/shadow passes as well.
  vec2 limits=INSTANCE_CUSTOM.a<.25?core_fade:(INSTANCE_CUSTOM.a<.75?detail_fade:close_fade);
  float remain=1.0-smoothstep(limits.x,limits.y,length(origin.xz-stream_camera.xz));
  // World-root variation staggers individual cutout coverage across the
  // wide overlap. No screen-space temporal noise or renderer-only HLOD.
  float rank=variation.b*.60;
  plant_coverage=smoothstep(rank,rank+.40,remain);
 }
 float wind=(sin(origin.x*.21+origin.z*.18-clock*1.5+variation.r*6.28)+.32*sin(origin.z*.51+clock*2.7));
 // Actual sparse metric footprint only: no body-center disc.
 vec3 pressure=trodden(origin.xz);
 float pressed=clamp(pressure.z,0.,1.);
 vec3 travel=vec3(pressure.x,0.,pressure.y);
 // Instance yaw/scale stays as authored; transform world travel to the
 // original grass card local axes without moving the grounded root.
 vec2 local_travel=vec2(dot(travel,normalize(MODEL_MATRIX[0].xyz)),dot(travel,normalize(MODEL_MATRIX[2].xyz)));
 VERTEX.x+=height_m*.09*wind*wind_response*blade_weight*blade_weight;
 VERTEX.z+=height_m*.04*wind*wind_response*blade_weight;
 VERTEX.xz+=local_travel*height_m*.58*blade_weight*blade_weight*pressed;
 VERTEX.y-=height_m*.78*blade_weight*pressed;
}
void fragment(){
 vec4 tex=texture(plant_color,UV);
 ALPHA=tex.a*plant_coverage;
 ALPHA_SCISSOR_THRESHOLD=alpha_cutoff;
 // Actual photographed/source color. Low stems are naturally dark
 // inside their own canopy; no projected terrain stripes or fake discs.
 vec3 moisture=mix(vec3(1.02,.96,.78),vec3(.86,1.0,.90),variation.g);
 ALBEDO=clamp(tex.rgb*leaf_gain*mix(base_dark,1.0,blade_weight)*mix(.92,1.06,variation.r)*moisture,vec3(0.),vec3(1.));
 BACKLIGHT=ALBEDO*leaf_backlight;
 ROUGHNESS=.89;
 if(!FRONT_FACING){NORMAL=-NORMAL;}
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,.64));
 if(use_normal){NORMAL_MAP=texture(plant_normal,UV).rgb;NORMAL_MAP_DEPTH=.55;}
}
