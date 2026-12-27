shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D green_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool observed_scenic_pbr_enabled=false;
uniform bool observed_source_appearance_enabled=false;
uniform sampler2D observed_source_detail_1m:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D observed_source_detail_near20cm:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D observed_source_detail_remote20cm:filter_linear_mipmap_anisotropic,repeat_disable;

uniform sampler2D green_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D green_ao:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D green_rough:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_orm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D observed_medium_roles:filter_linear_mipmap,repeat_disable;
uniform sampler2D observed_macro_chroma:filter_linear_mipmap,repeat_disable;
uniform bool observed_macro_enabled=false;
uniform sampler2D observed_regional_chroma:filter_linear_mipmap,repeat_disable;
uniform bool observed_regional_chroma_enabled=false;
uniform sampler2D ocean_source_mask:filter_nearest,repeat_disable;
uniform vec2 source_origin_xz=vec2(-30230.,-20070.);
uniform vec2 source_size=vec2(926.,806.);
uniform float source_step=40.;
varying vec3 p;
float visual_curvature(vec2 xz){
 float r=length(xz);
 // Smoothly preserve measured local/collar edge exactly; authored far
 // earth curvature approaches the spherical small-angle solution.
 return r*r/12742000.*smoothstep(500.,2000.,r);
}
void vertex(){
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 VERTEX.y-=visual_curvature(wp.xz);
 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
// Premultiplied measured source chroma data, not a source_color sampler.
// Preserve the current physical PBR albedo luminance exactly and transfer
// confidence-weighted chroma only, so aerial direct sunlight or shadow does
// not become fake diffuse lighting. Unsupported samples remain unchanged.
vec3 measured_chroma(vec3 base,vec2 uv,float strength){
 if(!observed_macro_enabled||any(lessThan(uv,vec2(0.)))||any(greaterThan(uv,vec2(1.))))return base;
 vec4 sample_data=texture(observed_macro_chroma,uv);
 float confidence=sample_data.a;
 if(confidence<.003)return base;
 vec3 y=vec3(.2126,.7152,.0722);
 vec3 observed=sample_data.rgb*2./max(confidence,.003);
 observed/=max(dot(observed,y),.0001);
 vec3 candidate=observed*dot(base,y);
 return mix(base,candidate,clamp(confidence*strength,0.,1.));
}
// Broad actual source only outside the exact original local atlas domain.
vec3 measured_regional_chroma(vec3 base,vec2 q){
 if(!observed_regional_chroma_enabled)return base;
 if(all(greaterThanEqual(q,vec2(-1230.,-1470.)))&&all(lessThanEqual(q,vec2(770.,1530.))))return base;
 vec2 uv=(q-vec2(-3230.,-4470.))/7000.;
 if(any(lessThan(uv,vec2(0.)))||any(greaterThan(uv,vec2(1.))))return base;
 vec4 a=texture(observed_regional_chroma,uv);
 if(a.a<.003)return base;
 vec3 y=vec3(.2126,.7152,.0722);
 vec3 observed=a.rgb*2./max(a.a,.003);
 observed/=max(dot(observed,y),.0001);
 return mix(base,observed*dot(base,y),clamp(a.a*.9,0.,1.));
}
// Local lighting-suppressed luminance residual from true source photo,
// confidence-premultiplied and bounded. No direct source RGB or absolute
// photo luminance is used as diffuse; actual PBR remains physically lit.
float actual_surface_residual(sampler2D source_detail,vec2 uv){
 if(any(lessThan(uv,vec2(0.)))||any(greaterThan(uv,vec2(1.))))return 0.;
 vec4 a=texture(source_detail,uv);if(a.a<.004)return 0.;
 return clamp(a.r*2./a.a-1.,-1.,1.)*a.a;
}
float patch_feather(vec2 uv,vec2 m){
 vec2 edge=min(uv,vec2(1.)-uv)*m;
 return smoothstep(0.,3.,min(edge.x,edge.y));
}
float observed_appearance_factor(vec2 q){
 if(!observed_source_appearance_enabled)return 1.;
 vec2 uv=(q-vec2(-1230.,-1470.))/vec2(2000.,3000.);
 float detail=actual_surface_residual(observed_source_detail_1m,uv);
 vec2 nuv=(q-vec2(-230.,-70.))/320.;
 float nw=patch_feather(nuv,vec2(320.));
 if(nw>0.001)detail=mix(detail,actual_surface_residual(observed_source_detail_near20cm,nuv),nw);
 vec2 ruv=(q-vec2(-390.,10.))/vec2(120.,320.);
 float rw=patch_feather(ruv,vec2(120.,320.));
 if(rw>0.001)detail=mix(detail,actual_surface_residual(observed_source_detail_remote20cm,ruv),rw);
 return clamp(1.+detail*.34,.66,1.34);
}

void fragment(){
 vec2 sample_uv=((p.xz-source_origin_xz)/source_step+vec2(.5))/source_size;
 vec3 water_mask=texture(ocean_source_mask,sample_uv).rgb;
 // Actual Copernicus WBM class1 ocean, explicit support channel.
 // Unknown is not rendered as invented land or water.
 if(water_mask.g<.5||water_mask.r>.5){discard;}
 vec2 u=(p.xz-vec2(-1230.,-1470.))/vec2(2000.,3000.);
 float in_bounds=step(0.,u.x)*step(0.,u.y)*step(u.x,1.)*step(u.y,1.);
 vec3 role=texture(observed_medium_roles,u).rgb;
 float valid=in_bounds*smoothstep(.25,.95,role.b);
 float dry=mix(.055,mix(.055,.37,role.r),valid);
 float brightness=mix(1.,mix(.65,1.35,role.g),valid);
 vec2 uv=p.xz/1.6;vec2 leaf_uv=p.xz/2.;
 vec3 land=mix(textureLod(green_color,uv,6.).rgb,textureLod(leafy_color,leaf_uv,6.).rgb,dry)*brightness;
 // Source-supported regional ground was hard-clamped to texture mip 6 and
 // constant roughness even for a nearby camera. Use native footprint mips,
 // original true photographic micro maps, and the actual surveyed normal.
 float detail=0.;float roughness=.96;float ambient=1.;float specular=.2;
 if(observed_scenic_pbr_enabled){
  detail=valid*(1.-smoothstep(80.,300.,distance(CAMERA_POSITION_WORLD,p)))*(1.-water_mask.b);
  if(detail>.001){
   vec3 refined=mix(texture(green_color,uv).rgb,texture(leafy_color,leaf_uv).rgb,dry)*brightness;
   land=mix(land,refined,detail);
   vec3 ar=mix(vec3(texture(green_ao,uv).r,texture(green_rough,uv).r,0.),texture(leafy_orm,leaf_uv).rgb,dry);
   roughness=mix(.96,clamp(ar.g,.65,1.),detail);ambient=mix(1.,ar.r,detail*.5);specular=mix(.2,.35,detail);
   vec2 xy=mix(texture(green_normal,uv).rg,texture(leafy_normal,leaf_uv).rg,dry)*2.-1.;
   vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);vec3 perturb=vec3(xy.x,0.,xy.y);perturb-=n*dot(perturb,n);
   NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*detail*.52),0.)).xyz);
  }
 }
 // Freshwater classification retained; no inferred lake surface geometry.
 land=measured_regional_chroma(measured_chroma(land,u,.82),p.xz)*observed_appearance_factor(p.xz);
 ALBEDO=mix(land,vec3(.035,.095,.13),water_mask.b);
 ROUGHNESS=mix(roughness,.27,water_mask.b);
 SPECULAR=mix(specular,.52,water_mask.b);
 AO=ambient;
}
