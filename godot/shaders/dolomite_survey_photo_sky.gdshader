shader_type sky;
// Real equirectangular HDR radiance, rotated only in longitude to match the
// authored scene sun. Keep the actual angular sky pixels; remove only the
// source's synthetic groundward image to prevent smeared cloud horizons.
uniform sampler2D panorama: source_color,repeat_enable,filter_linear;
uniform float source_rotation:hint_range(-1.0,1.0)=0.26719;
uniform vec3 horizon_radiance=vec3(.440,.473,.574);
uniform vec3 lower_radiance=vec3(.139,.154,.208);
uniform float diffuse_ceiling=2.8;
// Visible atmosphere calibration only; never modifies the lighting cubemap.
// The ungraded HDR is retained as the actual measured light source.
uniform float visible_airlight_strength:hint_range(0.0,0.65)=0.38;
void sky(){
 vec3 d=normalize(EYEDIR);
 float longitude=atan(d.x,-d.z)/TAU;
 float latitude=acos(clamp(d.y,-1.0,1.0))/PI;
 vec2 uv=vec2(fract(longitude+source_rotation),latitude);
 vec3 photo=texture(panorama,uv).rgb;
 vec3 ground=mix(horizon_radiance,lower_radiance,smoothstep(.03,.70,-d.y));
 float true_sky=1.0-smoothstep(.460,.486,latitude);
 vec3 c=mix(ground,photo,true_sky);
 if(AT_CUBEMAP_PASS){
  float peak=max(c.r,max(c.g,c.b));
  c*=min(1.0,diffuse_ceiling/max(.001,peak));
 }else{
  // Correct the low-angle photographic blue cast while preserving the
  // actual cloud structure, luminance highlights and solar disk. The
  // haze is strongest along the long atmospheric path near the horizon.
  float peak=max(c.r,max(c.g,c.b));
  float blue_excess=max(0.0,c.b-max(c.r,c.g))/max(.001,peak);
  float clear_blue=smoothstep(.10,.39,blue_excess)*(1.0-smoothstep(.72,1.8,peak));
  float horizon_weight=1.0-smoothstep(.03,.65,max(0.0,d.y));
  vec3 airlight=mix(vec3(.21,.41,.69),vec3(.31,.49,.68),horizon_weight);
  c=mix(c,airlight,visible_airlight_strength*clear_blue*mix(.72,1.15,horizon_weight)*true_sky);
 }
 COLOR=min(c,vec3(40.0));
}
