shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D snow_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_patch_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scree_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ice_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ice_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform float snow_renderer_gain=1.0;
uniform float rock_renderer_gain=1.0;
uniform bool sentinel_art=false;
uniform sampler2D sentinel_roles:repeat_disable,filter_linear_mipmap,hint_default_black;
uniform sampler2D sentinel_detail:repeat_disable,filter_linear_mipmap,hint_default_black;
uniform sampler2D ice_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;

// Native opt-in: existing 30m elevation sampled in exact registered UVs.
// This is an analytical terrain visibility proxy, not aerial/satellite colour.
uniform bool survey_relief_visual=false;
uniform sampler2D survey_relief_map:repeat_disable,filter_linear,hint_default_white;
uniform bool survey_sun_occlusion=false;
uniform float survey_shadow_end_m=420.0;
varying vec3 world_p;
varying vec3 world_n;
varying vec3 geology;
void vertex(){
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 geology=COLOR.rgb;
}
// Source-derived curvature and relief at every GLO-30 post, with artistic
// photographic PBR blending. No invented satellite colour or collider cracks.
float hash21(vec2 p){
 vec3 v=fract(vec3(p.x,p.y,p.x)*0.1031);
 v+=dot(v,v.yzx+33.33);
 return fract((v.x+v.y)*v.z);
}
float noise2(vec2 p){
 vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),f.x),mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0,1.0)),f.x),f.y);
}
vec2 rot2(vec2 v,float angle){
 float c=cos(angle),s=sin(angle);
 return vec2(c*v.x-s*v.y,s*v.x+c*v.y);
}
vec3 project_color(sampler2D tx,vec3 p,vec3 w,float angle){
 return texture(tx,rot2(p.zy,angle)).rgb*w.x+texture(tx,rot2(p.xz,angle)).rgb*w.y+texture(tx,rot2(p.xy,angle)).rgb*w.z;
}
vec2 project_normal(sampler2D tx,vec2 uv,float angle){
 return rot2(texture(tx,rot2(uv,angle)).xy*2.0-1.0,-angle);
}
void fragment(){
 vec3 n=normalize(world_n);
 vec3 w=pow(abs(n),vec3(3.0));w/=max(w.x+w.y+w.z,0.001);
 float altitude=world_p.y+5000.0;
 vec2 xz=world_p.xz;
 float slope=1.0-n.y;
 float broad=noise2(xz/180.0);
 float weather=noise2(xz/43.0+vec2(13.2,7.4));
 float regional=0.64*broad+0.36*weather;
 // Actual convex source ridges and concave gullies, not merely noise.
 float valley=smoothstep(0.48,0.77,geology.r);
 float ridge=1.0-smoothstep(0.22,0.51,geology.r);
 float rough=smoothstep(0.12,0.70,geology.g);
 float steep=smoothstep(0.075,0.40,slope);
 float wind=smoothstep(0.03,0.59,dot(n.xz,normalize(vec2(-0.82,0.57))));
 float moraine=1.0-smoothstep(5550.0,6350.0,altitude);
 float high=smoothstep(7550.0,8600.0,altitude);
 float sunward=smoothstep(0.04,0.64,dot(n.xz,normalize(vec2(-0.43,0.59))));
 float exposed=clamp(steep*(0.71+0.28*regional)+ridge*smoothstep(0.035,0.22,slope)*0.21+wind*rough*0.14+moraine*(0.30+0.24*(1.0-valley))+sunward*steep*0.09-valley*(1.0-steep)*0.12,0.0,0.97);
 if (survey_relief_visual) {
  // Source morphology guides patch boundaries even on distant slopes.
  // Emphasize exposed jagged rock and snow retained in concave gullies,
  // not a uniform white coat or camera-dependent material classification.
  float ridge_rock=smoothstep(0.055,0.31,slope)*(0.58+0.34*rough+0.08*geology.b);
  ridge_rock*=1.0-0.34*valley*(1.0-steep);
  exposed=clamp(max(exposed,ridge_rock*(0.78+0.22*regional)),0.0,0.97);
 }
 vec4 source_role=vec4(0.0),source_detail=vec4(0.5);
 float source_confidence=0.0,observed_band=0.0;
 if(sentinel_art){
  vec2 source_uv=(xz-vec2(-3840.,-1920.))/7680.;
  source_role=texture(sentinel_roles,source_uv);
  source_detail=texture(sentinel_detail,source_uv);
  // Source edge is continuous into a bounded render-only material seam.
  vec2 edge_dist=max(max(-source_uv,source_uv-vec2(1.)),vec2(0.))*7680.;
  float source_fade=1.-smoothstep(0.,240.,max(edge_dist.x,edge_dist.y));
  source_confidence=source_role.g*source_fade;
  observed_band=smoothstep(.02,.85,source_role.a)*source_confidence;
  float mapped_rock=clamp(source_role.r*1.07,0.,.92);
  // Preserve actual mixed dark mineral strips; true snow evidence also
  // reduces arbitrary bare-ridge placement. Unobserved source uses old role.
  exposed=mix(exposed,clamp(max(mapped_rock,steep*.12),0.0,.97),source_confidence*.78);
 }
 float drift=clamp(valley*(1.0-steep)*(0.60+0.25*regional)+(1.0-wind)*0.16,0.0,0.95);
 float crust=high*wind*(0.35+0.65*ridge)*(1.0-exposed);
 float scree=clamp(0.12+0.26*weather+0.43*moraine+0.20*valley*(1.0-steep)-0.16*ridge,0.0,0.88);
 float distance_m=length(CAMERA_POSITION_WORLD-world_p);
 float far_mix=smoothstep(110.0,980.0,distance_m);
 // Continuous irregular world-metre warp + independent planar rotations.
 // Albedo, roughness and normal map use the same primary coordinates.
 vec3 warp=vec3(noise2(xz/57.0+vec2(2.4,8.7)),noise2(xz/72.0+vec2(7.7,1.3)),noise2(xz/48.0+vec2(19.2,3.8)))-0.5;
 vec3 snow_p=(world_p+warp*5.2)/4.0;
 vec3 rock_p=(world_p+warp*7.0)/5.5;
 if(sentinel_art){snow_p=(world_p+warp*4.5)/3.2;rock_p=(world_p+warp*9.)/7.6;}
 const float SROT=0.57;
 const float RROT=-0.42;
 vec3 snow_near=project_color(snow_albedo,snow_p,w,SROT);
 vec3 snow_patch=project_color(snow_patch_albedo,(world_p+warp*8.0)/23.0+vec3(1.4,0.8,2.1),w,-0.91);
 float patch_mix=clamp(0.12+0.26*weather+0.18*moraine+0.16*crust-0.16*drift,0.10,0.55);
 vec3 snow_photo=mix(snow_near,snow_patch,patch_mix);
 // Clean powder above the snowline, moraine dust lower down, wind crust
 // on exposed high-altitude ridges. Never emissive pure white.
 vec3 tint=mix(vec3(0.98,1.0,1.025),vec3(0.96,0.92,0.88),moraine*0.65);
 vec3 snow=clamp(snow_photo*1.48*tint*(0.93+0.10*regional+0.06*drift),vec3(0.09),vec3(0.78));
 snow=mix(snow,snow*(0.78+0.23*regional),far_mix*0.65);
 vec3 stone_cliff=project_color(rock_albedo,rock_p,w,RROT);
 vec3 stone_scree=project_color(scree_albedo,(world_p+warp*12.0)/19.0+vec3(2.5,1.3,0.7),w,0.77);
 vec3 rock_photo=mix(stone_cliff,stone_scree,scree);
 float rock_luma=dot(rock_photo,vec3(0.2126,0.7152,0.0722));
 vec3 stone=mix(rock_photo,rock_luma*vec3(0.91,0.98,1.05),0.83)*0.82;
 if(sentinel_art){
  // Actual high-alpine bare mineral is darker and less blue than the
  // previous all-white shader. Preserve scan's intrinsic spatial detail.
  stone=mix(rock_photo,rock_luma*vec3(1.02,1.0,.94),.82)*.86;
  float macro=smoothstep(100.,1200.,distance_m);
  stone=mix(stone,vec3(.16,.155,.145),macro*.38);
  snow=mix(snow,snow*vec3(.91,.93,.95),source_confidence*.55);
 }

 stone*=0.76+0.34*regional;
 // Real concave glacier morphology guides artistic blue ice foliation.
 // Fine crevasse traces are colour/roughness only, no false survey trench.
 float glacial=smoothstep(5350.0,5900.0,altitude)*(1.0-smoothstep(7250.0,8050.0,altitude));
 glacial*=1.0-smoothstep(0.095,0.30,slope);
 glacial*=(0.26+0.74*valley)*(1.0-exposed);
 // Short, irregular, sparse fractured ice contours; no global periodic lines.
 vec2 flow_uv=rot2(xz,0.54);
 float crease_field=noise2(flow_uv/vec2(23.0,8.0)+vec2(noise2(xz/60.0)*1.6,noise2(xz/47.0)*1.3));
 float fracture=(1.0-smoothstep(0.018,0.055,abs(crease_field-0.48)))*smoothstep(0.40,0.73,noise2(xz/21.0+vec2(9.4,17.2)));
 float ice=clamp(glacial*(0.32*smoothstep(0.32,0.71,weather)+0.34*fracture),0.0,0.65);
 // Thin close cracks fade naturally with distance, broad ice zones remain.
 ice*=1.0-far_mix*0.48;
 if(sentinel_art){
  // Explicit measured optical-band evidence is not fracture depth.
  // Remove invented diffuse periodic creases from source-valid pixels.
  ice=mix(ice,clamp(source_role.b*.14+observed_band*.52,0.,.86),source_confidence);
 }

 float snow_rough=project_color(snow_roughness,snow_p,w,SROT).r;
 float rock_rough=project_color(rock_roughness,rock_p,w,RROT).r;
 ROUGHNESS=mix(clamp(snow_rough*0.78+0.18-crust*0.10,0.50,0.94),clamp(rock_rough,0.58,0.95),exposed);
 if (ice>0.002) {
  vec3 ice_p=(world_p+warp*4.0)/8.5;
  vec3 ice_photo=project_color(ice_albedo,ice_p,w,0.19);
  float ice_luma=dot(ice_photo,vec3(0.2126,0.7152,0.0722));
  vec3 glacial_ice=clamp(mix(ice_photo,ice_luma*vec3(0.88,1.05,1.18),0.65)*1.30,vec3(0.07),vec3(0.55));
  snow=mix(snow,glacial_ice,ice*0.62);
  if(sentinel_art){
   snow=mix(snow,glacial_ice*vec3(.88,.96,1.02),observed_band*.46);
   snow*=1.-observed_band*.11;
  }

  ROUGHNESS=mix(ROUGHNESS,clamp(project_color(ice_roughness,ice_p,w,0.19).r,0.28,0.60),ice);
 }
 ALBEDO=mix(snow*snow_renderer_gain,stone*rock_renderer_gain,exposed);
 if(sentinel_art){
  // Broad actual registered photo contrast. Never interpret reflectance
  // values as elevations or reproduce clouds. Bounded optical shading cue.
  float registered_contrast=(source_detail.r-.5)*2.;
  ALBEDO*=mix(1.,clamp(exp(registered_contrast*.75),.70,1.18),source_confidence*.90);
  SPECULAR=.13;
 }

 if (survey_relief_visual) {
  // Match source post centers: 257 samples across exactly 7680 metres.
  vec2 relief_uv=((xz-vec2(-3840.0,-1920.0))/30.0+vec2(0.5))/257.0;
  vec3 horizon=texture(survey_relief_map,relief_uv).rgb;
  // Sky visibility estimates indirect occlusion throughout the map. The
  // directional visibility channel is a bounded far-shadow approximation;
  // no double shading in the normal near dynamic shadow range.
  float far_shadow=smoothstep(survey_shadow_end_m*0.68,survey_shadow_end_m*1.35,distance_m);
  // Even a close tire may be under a remote mountain's shadow outside
  // the realtime cascade. B excludes casters closer than 420m.
  float direct_mask=survey_sun_occlusion?mix(horizon.b,horizon.r,far_shadow):1.0;
  AO=clamp(mix(0.58,1.0,horizon.g)*mix(0.46,1.0,direct_mask),0.25,1.0);
  // The actual source visibility raster is only registered to the
  // original 7.68km map. Blend its bounded edge into neutral exterior
  // occlusion, rather than clamping the last pixel across mountains.
  if(sentinel_art){
   vec2 registered_uv=(xz-vec2(-3840.,-1920.))/7680.;
   vec2 d=max(max(-registered_uv,registered_uv-vec2(1.)),vec2(0.))*7680.;
   AO=mix(AO,1.,smoothstep(0.,240.,max(d.x,d.y)));
  }

  AO_LIGHT_AFFECT=survey_sun_occlusion?0.76*max(far_shadow,1.0-horizon.b):0.0;
  // Dry granite and snow diffuse strongly, but don't resemble glazed wax.
  ROUGHNESS=max(ROUGHNESS,mix(0.72,0.81,exposed)*(1.0-0.22*ice));
 }

 // Real source normals already describe distant ridges. Skip six micro
 // normal reads on the far coherent pixels; keep close normal detail.
 if (far_mix<0.98) {
  vec2 sx=mix(project_normal(snow_normal,snow_p.zy,SROT),project_normal(rock_normal,rock_p.zy,RROT),exposed);
  vec2 sy=mix(project_normal(snow_normal,snow_p.xz,SROT),project_normal(rock_normal,rock_p.xz,RROT),exposed);
  vec2 sz=mix(project_normal(snow_normal,snow_p.xy,SROT),project_normal(rock_normal,rock_p.xy,RROT),exposed);
  if(sentinel_art && observed_band>.015){
   vec3 ip=(world_p+warp*4.)/4.5;
   sx=mix(sx,project_normal(ice_normal,ip.zy,.19),observed_band*.75);
   sy=mix(sy,project_normal(ice_normal,ip.xz,.19),observed_band*.75);
   sz=mix(sz,project_normal(ice_normal,ip.xy,.19),observed_band*.75);
  }
  vec3 perturb=vec3(0.0,sx.y,sx.x*sign(n.x))*w.x+vec3(sy.x,0.0,sy.y*sign(n.y))*w.y+vec3(sz.x*sign(n.z),sz.y,0.0)*w.z;
  perturb-=n*dot(perturb,n);
  NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*mix(0.38,0.0,far_mix)),0.0)).xyz);
 }
 SPECULAR=sentinel_art?mix(.12,.25,ice):(survey_relief_visual?mix(0.16,0.29,ice):mix(0.27,0.35,ice));
}
