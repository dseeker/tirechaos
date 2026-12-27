shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform float wind_clock=0.;
uniform sampler2D roles:filter_linear_mipmap,repeat_disable;
uniform sampler2D measured_relative_field:filter_linear_mipmap,repeat_disable;
uniform sampler2D observed_medium_roles:filter_linear_mipmap,repeat_disable;
uniform sampler2D observed_macro_chroma:filter_linear_mipmap,repeat_disable;
uniform bool observed_macro_enabled=false;
uniform bool observed_scenic_pbr_enabled=false;
uniform bool observed_source_appearance_enabled=false;
uniform sampler2D observed_source_detail_1m:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D observed_source_detail_near20cm:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D observed_source_detail_remote20cm:filter_linear_mipmap_anisotropic,repeat_disable;

uniform sampler2D green_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D green_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D green_ao:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D green_rough:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_orm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D path_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D path_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D path_orm:filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 world_p;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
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
 vec2 uv=world_p.xz/1.6;vec2 leaf_uv=world_p.xz/2.;vec2 map_uv=(world_p.xz-vec2(-230.,-70.))/320.;
 vec3 role=texture(roles,map_uv).rgb;
 float mown=smoothstep(.57,.77,role.r);float drier=mix(.055,.27,mown);
 float relative_field=mix(.85,1.15,texture(measured_relative_field,map_uv).r)*mix(1.,1.16,mown);
 float road=max(smoothstep(.20,.80,role.g),smoothstep(.3,.85,role.b)*.35);
 vec3 a=mix(texture(green_color,uv).rgb,texture(leafy_color,leaf_uv).rgb,drier)*relative_field;
 vec3 n=mix(texture(green_normal,uv).rgb,texture(leafy_normal,leaf_uv).rgb,drier);
 vec3 ar=mix(vec3(texture(green_ao,uv).r,texture(green_rough,uv).r,0.),texture(leafy_orm,leaf_uv).rgb,drier);
 vec2 puv=world_p.xz;vec3 near_color=mix(a,texture(path_color,puv).rgb,road);vec3 near_n=mix(n,texture(path_normal,puv).rgb,road);vec3 arm=mix(ar,texture(path_orm,puv).rgb,road);
 // The separate visual collar has the same source-ground physical material
 // by its near edge, and exact same observed medium role source as far context
 // by its outer edge. No direct ortho image used as close diffuse.
 vec2 outside=max(max(-map_uv,map_uv-vec2(1.)),vec2(0.))*320.;float t=smoothstep(0.,40.,max(outside.x,outside.y));
 vec2 mu=(world_p.xz-vec2(-1230.,-1470.))/vec2(2000.,3000.);float inside=step(0.,mu.x)*step(0.,mu.y)*step(mu.x,1.)*step(mu.y,1.);
 vec3 mr=texture(observed_medium_roles,mu).rgb;float valid=inside*smoothstep(.25,.95,mr.b);float dry=mix(.055,mix(.055,.37,mr.r),valid);float brightness=mix(1.,mix(.65,1.35,mr.g),valid);
 vec3 far_color=mix(textureLod(green_color,uv,6.).rgb,textureLod(leafy_color,leaf_uv,6.).rgb,dry)*brightness;
 float detail=0.;
 vec3 far_arm=vec3(1.,.96,0.);
 if(observed_scenic_pbr_enabled){
  detail=valid*(1.-smoothstep(80.,300.,distance(CAMERA_POSITION_WORLD,world_p)));
  if(detail>.001){
   vec3 refined=mix(texture(green_color,uv).rgb,texture(leafy_color,leaf_uv).rgb,dry)*brightness;
   far_color=mix(far_color,refined,detail);
   far_arm=mix(vec3(texture(green_ao,uv).r,texture(green_rough,uv).r,0.),texture(leafy_orm,leaf_uv).rgb,dry);
   vec2 xy=mix(texture(green_normal,uv).rg,texture(leafy_normal,leaf_uv).rg,dry)*2.-1.;
   vec3 n0=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);vec3 perturb=vec3(xy.x,0.,xy.y);perturb-=n0*dot(perturb,n0);
   NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n0+perturb*t*detail*.52),0.)).xyz);
  }
 }
 float sea=1.-smoothstep(-42.45,-41.,world_p.y);far_color=mix(far_color,vec3(.035,.095,.13),sea);
 vec3 base=mix(near_color,far_color,t);
 ALBEDO=measured_chroma(base,mu,mix(.55,.82,t))*mix(1.,observed_appearance_factor(world_p.xz),mix(1.-smoothstep(.2,.8,role.b)*.8,1.,t));NORMAL_MAP=mix(near_n,vec3(.5,.5,1.),t);NORMAL_MAP_DEPTH=1.;AO=mix(arm.r,mix(1.,far_arm.r,detail*.5*(1.-sea)),t);ROUGHNESS=mix(clamp(arm.g,.65,1.),mix(mix(.96,clamp(far_arm.g,.65,1.),detail),.27,sea),t);METALLIC=0.;SPECULAR=mix(.35,mix(mix(.2,.35,detail),.52,sea),t);
}
