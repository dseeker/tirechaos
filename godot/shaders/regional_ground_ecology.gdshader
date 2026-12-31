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
uniform bool replacement_eligible=false;
uniform bool replacement_active=false;
uniform bool replacement_calibrated=false;
uniform sampler2D replacement_mask:filter_nearest,repeat_disable;
uniform vec4 replacement_rect=vec4(0.,0.,1.,1.);
uniform vec3 replacement_camera=vec3(0.);
varying float plant_coverage;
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
 if(replacement_active && replacement_eligible){
  vec2 uv=(origin.xz-replacement_rect.xy)/replacement_rect.zw;
  if(all(greaterThanEqual(uv,vec2(0.))) && all(lessThanEqual(uv,vec2(1.)))){
   vec2 dims=vec2(textureSize(replacement_mask,0));
   float mask=textureLod(replacement_mask,(uv*(dims-1.)+.5)/dims,0.).r;
   float coverage=smoothstep(.35,.68,mask);
   float camera_range=length(origin.xz-replacement_camera.xz);
   float old_share=1.-coverage*(1.-smoothstep(replacement_calibrated?6.:10.,replacement_calibrated?15.:19.,camera_range));
   if(replacement_calibrated){
    // Static per-root coverage, not screen/temporal noise. The source
    // renderer begins density taper at 6 m; old source joins gradually.
    float rank=variation.b*.60;
    plant_coverage*=smoothstep(rank,rank+.40,old_share);
   }else{plant_coverage*=old_share;}
  }
 }
 float wind=(sin(origin.x*.21+origin.z*.18-clock*1.5+variation.r*6.28)+.32*sin(origin.z*.51+clock*2.7));
 float near_tire=1.0-smoothstep(.12,1.15,length(origin.xz-tire_position.xz));
 VERTEX.x+=height_m*.09*wind*wind_response*blade_weight*blade_weight;
 VERTEX.z+=height_m*.04*wind*wind_response*blade_weight;
 VERTEX.y-=near_tire*tire_motion*height_m*.44*blade_weight;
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

