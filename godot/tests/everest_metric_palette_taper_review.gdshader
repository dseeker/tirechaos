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
// Native opt-in: existing 30m elevation sampled in exact registered UVs.
// This is an analytical terrain visibility proxy, not aerial/satellite colour.
uniform bool survey_relief_visual=false;
uniform sampler2D survey_relief_map:repeat_disable,filter_linear,hint_default_white;
uniform bool survey_sun_occlusion=false;
uniform float survey_shadow_end_m=420.0;
// Isolated source review only: explicit geologic analogs, not mapped facies.
uniform sampler2D cliff04_ah:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff04_nr:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff05_ah:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff05_nr:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_height:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D palette_shape:repeat_disable,filter_nearest;
uniform sampler2D palette_shape_valid:repeat_disable,filter_nearest;
uniform sampler2D dated_taper:repeat_disable,filter_nearest;
uniform vec2 shape_origin;
varying float source_review_mask;
varying vec3 world_p;
varying vec3 world_n;
varying vec3 geology;
void vertex(){
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 geology=COLOR.rgb;source_review_mask=COLOR.a;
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
// Deterministic phase translation only. No scaling, projection rotation or
// stretching, so actual scan metric period and vertical bedding stay intact.
// Phase anchors are shared by neighbor cells, so blends are continuous.
vec2 tile_phase(vec2 anchor,float seed){
 return vec2(hash21(anchor+vec2(seed,seed*2.7)),hash21(anchor+vec2(seed*3.1,-seed)));
}
vec4 phase_sample(sampler2D tx,vec2 uv,vec2 gx,vec2 gy,float seed){
 vec2 grid=uv/3.5;vec2 i=floor(grid);vec2 f=fract(grid);f=f*f*(3.0-2.0*f);
 vec4 a=textureGrad(tx,uv+tile_phase(i,seed),gx,gy);
 vec4 b=textureGrad(tx,uv+tile_phase(i+vec2(1.0,0.0),seed),gx,gy);
 vec4 c=textureGrad(tx,uv+tile_phase(i+vec2(0.0,1.0),seed),gx,gy);
 vec4 d=textureGrad(tx,uv+tile_phase(i+vec2(1.0,1.0),seed),gx,gy);
 return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}
vec4 material_triplanar(sampler2D tx,vec3 p,vec3 w,vec3 gx,vec3 gy,float seed){
 return phase_sample(tx,p.zy,gx.zy,gy.zy,seed+7.13)*w.x+phase_sample(tx,p.xz,gx.xz,gy.xz,seed+11.37)*w.y+phase_sample(tx,p.xy,gx.xy,gy.xy,seed+17.01)*w.z;
}
vec4 material_normal_rough(sampler2D tx,vec3 p,vec3 w,vec3 n,vec3 gx,vec3 gy,float seed){
 // One phase sample per projection contains both normal and roughness.
 // Do not sample the same packed channel twice for normal + roughness.
 vec4 ra=phase_sample(tx,p.zy,gx.zy,gy.zy,seed+7.13);vec4 rb=phase_sample(tx,p.xz,gx.xz,gy.xz,seed+11.37);vec4 rc=phase_sample(tx,p.xy,gx.xy,gy.xy,seed+17.01);
 vec2 a=ra.xy*2.0-1.0,b=rb.xy*2.0-1.0,c=rc.xy*2.0-1.0;
 vec3 q=vec3(0.0,a.y,a.x*sign(n.x))*w.x+vec3(b.x,0.0,b.y*sign(n.y))*w.y+vec3(c.x*sign(n.z),c.y,0.0)*w.z;
 return vec4(q-n*dot(q,n),ra.a*w.x+rb.a*w.y+rc.a*w.z);
}
void fragment(){
 // Derivatives evaluated in uniform flow BEFORE any source validity branches.
 vec3 pixel_dx=dFdx(world_p);vec3 pixel_dy=dFdy(world_p);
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
 float snow_rough=project_color(snow_roughness,snow_p,w,SROT).r;
 float rock_rough=project_color(rock_roughness,rock_p,w,RROT).r;
 ROUGHNESS=mix(clamp(snow_rough*0.78+0.18-crust*0.10,0.50,0.94),clamp(rock_rough,0.58,0.95),exposed);
 if (ice>0.002) {
  vec3 ice_p=(world_p+warp*4.0)/8.5;
  vec3 ice_photo=project_color(ice_albedo,ice_p,w,0.19);
  float ice_luma=dot(ice_photo,vec3(0.2126,0.7152,0.0722));
  vec3 glacial_ice=clamp(mix(ice_photo,ice_luma*vec3(0.88,1.05,1.18),0.65)*1.30,vec3(0.07),vec3(0.55));
  snow=mix(snow,glacial_ice,ice*0.62);
  ROUGHNESS=mix(ROUGHNESS,clamp(project_color(ice_roughness,ice_p,w,0.19).r,0.28,0.60),ice);
 }
 ALBEDO=mix(snow*snow_renderer_gain,stone*rock_renderer_gain,exposed);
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
  vec3 perturb=vec3(0.0,sx.y,sx.x*sign(n.x))*w.x+vec3(sy.x,0.0,sy.y*sign(n.y))*w.y+vec3(sz.x*sign(n.z),sz.y,0.0)*w.z;
  perturb-=n*dot(perturb,n);
  NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*mix(0.38,0.0,far_mix)),0.0)).xyz);
 }
 SPECULAR=survey_relief_visual?mix(0.16,0.29,ice):mix(0.27,0.35,ice);
 // No sampled art is applied outside the conservative qualified shape footprint.
 // Exact four source posts and every 30m stencil were qualified upstream.
 vec2 sp=(xz-shape_origin)/5.0;
 ivec2 si=ivec2(floor(sp));
 if (source_review_mask>0.0 && all(greaterThanEqual(si,ivec2(0))) && all(lessThan(si,ivec2(192)))) {
  float va=texelFetch(palette_shape_valid,si,0).r,vb=texelFetch(palette_shape_valid,si+ivec2(1,0),0).r,vc=texelFetch(palette_shape_valid,si+ivec2(0,1),0).r,vd=texelFetch(palette_shape_valid,si+ivec2(1,1),0).r;
  vec2 dp=(xz-vec2(-3840.0,-1920.0))/10.0;ivec2 di=ivec2(floor(dp));
  if (min(min(va,vb),min(vc,vd))>.999 && all(greaterThanEqual(di,ivec2(0))) && all(lessThan(di,ivec2(768)))) {
   vec4 a=texelFetch(palette_shape,si,0),b=texelFetch(palette_shape,si+ivec2(1,0),0),c=texelFetch(palette_shape,si+ivec2(0,1),0),d=texelFetch(palette_shape,si+ivec2(1,1),0);
   // Only the derived eligibility/class-confidence field is read. Its RGB
   // channels are zero outside valid source and A is the exact original valid
   // flag. No source reflectance values are sampled by this shader.
   vec4 da=texelFetch(dated_taper,di,0),db=texelFetch(dated_taper,di+ivec2(1,0),0),dc=texelFetch(dated_taper,di+ivec2(0,1),0),dd=texelFetch(dated_taper,di+ivec2(1,1),0);
   if (min(min(da.a,db.a),min(dc.a,dd.a))>.999) {
    vec2 f=fract(sp);vec4 shape=mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
    vec2 fd=fract(dp);vec4 date_field=mix(mix(da,db,fd.x),mix(dc,dd,fd.x),fd.y);
    float safe_date=date_field.r;
    float blend=min(min(shape.a,source_review_mask),safe_date);
    // Class conflict means neutral prior, not an invalid material cell.
    // Interior confidence is already zero towards opposing-class boundaries.
    float snow_prior=date_field.g;
    float rock_prior=date_field.b;
    if (blend>0.0) {
    // Actual slopes are sin(slope) from exact relative 5/15/30m stencils.
    // Snow accumulates on moderate concave shelves; steep faces stay exposed.
    float seat=shape.r*(1.0-smoothstep(.57,.87,shape.g));
    float face=smoothstep(.48,.91,max(shape.g,shape.b*.84));
    float exposed_shape=clamp(smoothstep(.30,.82,shape.g)*.79+face*.34-seat*.55,0.0,1.0);
    exposed_shape*=1.0-snow_prior*.17*(1.0-face);
    exposed_shape=mix(exposed_shape,max(exposed_shape,.60+face*.24),rock_prior*.35);
    // Source dated luma/chroma never alters candidate albedo. Only the weak
    // mixed 20m class prior is used; local relief/physical PBR remains primary.
    // 12.656m stratified scanned marble on exposed wall analog; 20.002m
    // slate-gray fractured marble on moderate broad rock analog. NOT geology map.
    vec3 lp04=world_p/12.6565;vec3 lp05=world_p/20.0020+vec3(.31,.17,.43);vec3 lp_snow=world_p/2.0;
    float strata=face;
    vec3 gx04=pixel_dx/12.6565,gy04=pixel_dy/12.6565;vec3 gx05=pixel_dx/20.0020,gy05=pixel_dy/20.0020;vec3 gxs=pixel_dx/2.0,gys=pixel_dy/2.0;
    const float SEED04=14.27;const float SEED05=43.13;const float SEEDSNOW=67.83;
    vec4 ra=material_triplanar(cliff04_ah,lp04,w,gx04,gy04,SEED04);vec4 rb=material_triplanar(cliff05_ah,lp05,w,gx05,gy05,SEED05);vec4 r=mix(rb,ra,strata);
    vec4 na=material_normal_rough(cliff04_nr,lp04,w,n,gx04,gy04,SEED04);vec4 nb=material_normal_rough(cliff05_nr,lp05,w,n,gx05,gy05,SEED05);
    vec3 powder=material_triplanar(snow_albedo,lp_snow,w,gxs,gys,SEEDSNOW).rgb;float sh=material_triplanar(snow_height,lp_snow,w,gxs,gys,SEEDSNOW).r;
    // Heights are independently normalized source relative patterns, no
    // physical displacement or absolute height. Raised rock survives thin snow.
    float exposed_h=smoothstep(-.18,.18,exposed_shape-.5+(r.a-sh)*.32);
    float snow_r=material_triplanar(snow_roughness,lp_snow,w,gxs,gys,SEEDSNOW).r;
    vec3 p_snow=material_normal_rough(snow_normal,lp_snow,w,n,gxs,gys,SEEDSNOW).xyz;
    vec3 p_rock=mix(nb.xyz,na.xyz,strata);
    vec3 normal_world=normalize(n+mix(p_snow*.34,p_rock*.88,exposed_h));
    // Mipmapped metric normals are retained at every distance; subpixel
    // detail naturally integrates instead of forcing an arbitrary fade.
    vec3 view_normal=normalize((VIEW_MATRIX*vec4(normal_world,0.0)).xyz);
    NORMAL=normalize(mix(NORMAL,view_normal,blend));
    ALBEDO=mix(ALBEDO,mix(powder*snow_renderer_gain,r.rgb*rock_renderer_gain,exposed_h),blend);
    ROUGHNESS=mix(ROUGHNESS,mix(clamp(snow_r,.66,.97),clamp(mix(nb.a,na.a,strata),.56,.98),exposed_h),blend);
    SPECULAR=mix(SPECULAR,mix(.16,.27,exposed_h),blend);
    }
   }
  }
 }
}
