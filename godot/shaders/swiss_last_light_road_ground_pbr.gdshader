shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Survey road footprint is data, never a stretched photo of the ground.
// Actual CC0 ground PBR scans provide close material reflectance/normal/roughness.
uniform sampler2D source_road_mask:repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D whole_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_arm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D forest_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D forest_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D forest_arm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
// Optional native 4K originals, width 2m at each provider source page.
uniform bool near_full_pbr=false;
// Genuine original live-leaf pigment sampled from provider's own high
// vegetation mask, not aerial illumination or a made-up green.
uniform vec3 source_leaf_pigment=vec3(.18447499,.27049779,.04666509);
vec3 grass_canopy_color(vec3 src,float live_mask,float grass_role,float dist){
 vec3 weights=vec3(.2126,.7152,.0722);
 vec3 live=source_leaf_pigment*(dot(src,weights)/max(.0001,dot(source_leaf_pigment,weights)));
 // Retain original green leaf texels; source-color canopy proxy only in
 // actual grassy site roles. Close gaps retain genuine brown litter.
 float vegetation=1.-smoothstep(.2,.8,live_mask);
 float cover=clamp(grass_role*1.25,0.,1.)*mix(.68,.92,smoothstep(4.,18.,dist));
 return mix(src,live,vegetation*cover);
}
uniform sampler2D full_gravel_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_gravel_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_gravel_arm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_gravel_height:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_gravel_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_forest_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_forest_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_forest_arm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_forest_height:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_forest_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_grass_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_grass_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_grass_arm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_grass_height:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_grass_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D full_grass_leaf_mask:repeat_enable,filter_linear_mipmap_anisotropic;
// Optical ray through the genuine normalized displacement field only. Keep
// separate from physical geometry, never alter WORLD_VERTEX / tire contact.
vec2 source_uv(sampler2D height_tex,vec2 origin,vec2 max_shift){
 vec2 uv=origin;vec2 step_uv=max_shift/8.;float ray=0.;float depth=1.-textureLod(height_tex,uv,0.).r;
 for(int i=0;i<8;i++){
  if(ray>=depth)break;
  uv-=step_uv;ray+=.125;depth=1.-textureLod(height_tex,uv,0.).r;
 }
 float previous=1.-textureLod(height_tex,uv+step_uv,0.).r-(ray-.125);
 float current=depth-ray;
 return uv+step_uv*clamp(-current/max(.0001,previous-current),0.,1.);
}
// Optional actual solver-contact compression does not receive separate
// lighting or create a lifted strip. Read a bounded sparse world mask and
// modify the already source-PBR shaded ground reflectance only.
uniform sampler2D source_contact_atlas:repeat_disable,filter_linear;
uniform int source_contact_pages=0;
// Native optional authored stronger compressed reflectance; diagnostic is
// capture-only and false in all normal or Web paths.
uniform float source_contact_art_strength=1.45;
uniform bool source_contact_review_mask=false;
uniform vec2 source_contact_page_tiles[8];
float actual_contact_compaction(vec2 p){
 vec2 tile=floor(p/8.);
 for(int i=0;i<8;i++){
  if(i>=source_contact_pages)break;
  if(all(equal(tile,source_contact_page_tiles[i]))){
   vec2 local=clamp(fract(p/8.),vec2(.5/256.),vec2(255.5/256.));
   vec2 page=vec2(float(i%4),float(i/4));
   return texture(source_contact_atlas,(page+local)/vec2(4.,2.)).r;
  }
 }
 return 0.;
}
varying vec3 world_p;
varying vec3 world_n;
float border(vec2 p,vec4 r,float fade) {
 vec2 e=min(p-r.xy,r.zw-p);return smoothstep(0.0,fade,min(e.x,e.y));
}
vec2 uv_for(vec2 p,vec4 r){return clamp((p-r.xy)/(r.zw-r.xy),vec2(0),vec2(1));}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec3 n=normalize(world_n);
 vec2 p=world_p.xz;
 float dist=length(VERTEX);
 vec4 region=vec4(3520,800,3680,960);
 vec4 world_rect=vec4(-4960,-5280,5280,4960);
 // Actual orthophoto-derived, manually digitized road & verge mask. Native
 // 10cm mask aligns exact surveyed world coordinates. Closest ground never
 // samples the source aerial image as albedo.
 vec3 local=clamp(texture(source_road_mask,uv_for(p,region)).rgb,vec3(0),vec3(1));
 local/=max(.001,dot(local,vec3(1.0)));
 float area=border(p,region,6.0);
 float altitude=world_p.y+1000.;
 float steep=1.0-smoothstep(.48,.78,n.y);
 float sn=smoothstep(2220.,2760.,altitude)*(1.0-steep*.55);
 float rk=max(steep,smoothstep(2020.,2470.,altitude))*(1.0-sn);
 float outside_grass=max(0.0,1.0-rk-sn);
 vec3 outside=vec3(0.,outside_grass,0.);
 vec3 cover=mix(outside,local,area);
 rk*=1.0-area;sn*=1.0-area;
 float road=cover.r;float grass=cover.g;float ground=cover.b;
 float sum=max(.001,road+grass+ground+rk+sn);
 road/=sum;grass/=sum;ground/=sum;rk/=sum;sn/=sum;
 // Material projection uses real provider two-metre PBR scan dimensions.
 vec2 guv=p/2.0;vec2 fuv=p/2.;vec2 tuv=p/1.6;
 vec3 g=texture(gravel_color,guv).rgb;
 vec3 f=texture(forest_color,fuv).rgb;
 vec3 t=texture(grass_color,tuv).rgb;
 vec3 tri=pow(abs(n),vec3(3.0));tri/=max(.001,dot(tri,vec3(1)));
 vec3 r=texture(rock_color,world_p.zy/2.71).rgb*tri.x+texture(rock_color,p/2.71).rgb*tri.y+texture(rock_color,world_p.xy/2.71).rgb*tri.z;
 vec3 s=texture(snow_color,p/3.).rgb;
 vec3 surface=g*road+f*ground+t*grass+r*rk+s*sn;
 // Real geographic macro color only in distant terrain. Unlike the failed
 // previous scene, photographic canopy/road pixels never paint close ground.
 float macro=border(p,world_rect,180.)*smoothstep(105.,250.,dist)*(1.0-area*.94);
 ALBEDO=mix(surface,texture(whole_photo,uv_for(p,world_rect)).rgb*1.12,macro*.86);
 vec3 ga=texture(gravel_arm,guv).rgb;vec3 fa=texture(forest_arm,fuv).rgb;
 float rough=ga.g*road+fa.g*ground+texture(grass_roughness,tuv).r*grass+.86*rk+.87*sn;
 ROUGHNESS=clamp(rough,.45,.99);SPECULAR=.28;
 AO=mix(.92,clamp(ga.r*road+fa.r*ground+grass+rk+sn,0.0,1.0),.80*(1.0-smoothstep(15.,70.,dist)));
 vec2 xy=(texture(gravel_normal,guv).rg*2.-1.)*road+(texture(forest_normal,fuv).rg*2.-1.)*ground+(texture(grass_normal,tuv).rg*2.-1.)*grass+(texture(rock_normal,p/2.71).rg*2.-1.)*rk+(texture(snow_normal,p/3.).rg*2.-1.)*sn;
 vec3 perturb=vec3(xy.x,0,xy.y);perturb-=n*dot(perturb,n);
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*.82*(1.-smoothstep(22.,110.,dist))),0.0)).xyz);
 if(near_full_pbr && area>0.0 && rk+sn<0.98){
  // Project native tangent axes correctly. Source GL normal +Y maps to
  // image up / world -Z, not +Z. Respect the surveyed sloped surface.
  vec3 tangent=normalize(vec3(1.,0.,0.)-n*n.x);
  vec3 bitangent=normalize(cross(n,tangent));
  vec3 eye=normalize(CAMERA_POSITION_WORLD-world_p);
  float relief=1.-smoothstep(8.,18.,dist);
  vec2 slope=vec2(dot(eye,tangent),-dot(eye,bitangent))/max(.24,dot(eye,n));
  vec2 base=p/2.;
  // Scale values below are deliberately conservative art relief depths, not
  // measured vertical displacement from the site. Max 20mm offset in UV.
  vec2 gq=base;vec2 fq=base;vec2 tq=base;
  if(relief>0.001){
   if(road>.005)gq=source_uv(full_gravel_height,base,clamp(slope*.012*relief,vec2(-.02),vec2(.02)));
   if(ground>.005)fq=source_uv(full_forest_height,base,clamp(slope*.016*relief,vec2(-.02),vec2(.02)));
   if(grass>.005)tq=source_uv(full_grass_height,base,clamp(slope*.009*relief,vec2(-.02),vec2(.02)));
  }
  vec3 fc=texture(full_gravel_color,gq).rgb*road+texture(full_forest_color,fq).rgb*ground+grass_canopy_color(texture(full_grass_color,tq).rgb,texture(full_grass_leaf_mask,tq).r,grass,dist)*grass+r*rk+s*sn;
  vec3 packed_map=texture(full_gravel_arm,gq).rgb*road+texture(full_forest_arm,fq).rgb*ground+texture(full_grass_arm,tq).rgb*grass+vec3(1.,.86,0.)*rk+vec3(1.,.87,0.)*sn;
  vec2 nr=(texture(full_gravel_normal,gq).rg*2.-1.)*road+(texture(full_forest_normal,fq).rg*2.-1.)*ground*.85+(texture(full_grass_normal,tq).rg*2.-1.)*grass*.72+(texture(rock_normal,p/2.71).rg*2.-1.)*rk+(texture(snow_normal,p/3.).rg*2.-1.)*sn;
  float nz=sqrt(max(.012,1.-dot(nr,nr)));
  vec3 detail_n=normalize(tangent*nr.x+bitangent*nr.y+n*nz);
  float far_weight=smoothstep(45.,140.,dist);
  ALBEDO=mix(ALBEDO,fc,area*(1.-macro*.86));
  // Source Gravel Road ARM incorrectly carries near-zero green data;
  // standalone official original roughness is dry and strongly rough.
  float source_rough=texture(full_gravel_roughness,gq).r*road+texture(full_forest_roughness,fq).r*ground+texture(full_grass_roughness,tq).r*grass+.86*rk+.87*sn;
  ROUGHNESS=mix(ROUGHNESS,clamp(source_rough,.55,1.),area);METALLIC=0.;SPECULAR=mix(SPECULAR,.28,area);
  AO=mix(AO,packed_map.r,area*(1.-far_weight));
  NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(detail_n,0.)).xyz,area*(1.-far_weight)));
 }

 // Native optional, exact same surface material/light/shadows and terrain.
 // Actual contact load/slip mask changes source albedo and micro-relief as
 // an authored compressed/damp look, not measured soil displacement.
 if(source_contact_pages>0 && area>.001){
  float press=actual_contact_compaction(p)*area;
  float material_role=road+ground+grass;
  float visible_press=clamp(press*source_contact_art_strength,0.,1.30);
  float amount=visible_press*material_role;
  ALBEDO*=1.-visible_press*(.33*road+.47*ground+.38*grass);
  ROUGHNESS=mix(ROUGHNESS,clamp(ROUGHNESS-.14,.54,1.),clamp(amount*.75,0.,1.));
  NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(n,0.)).xyz,clamp(amount*.34,0.,.50)));
  // Genuine shader-coverage witness only: existing mask sampled in the
  // same surface fragments, never a new mark or marketing image.
  if(source_contact_review_mask && press>.025){
   ALBEDO=vec3(.8,.0,.8); EMISSION=vec3(120.0,.0,120.0);
  }
 }

}
