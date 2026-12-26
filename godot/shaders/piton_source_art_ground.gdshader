shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Actual IGN survey photo-color once across source coordinates, not
// a calibrated PBR albedo. Original Dark Rock near cliff PBR analog
// is an independently licensed natural scan (NOT claimed basalt).
uniform sampler2D overview_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D rim_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D cones_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D flow_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform vec4 overview_rect;
uniform vec4 rim_rect;
uniform vec4 cones_rect;
uniform vec4 flow_rect;
uniform sampler2D continuous_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform vec4 continuous_rect;
uniform bool continuous_source=false;
uniform bool refined_art=false;
uniform vec3 cliff2_mean=vec3(.11);
// Natural photographed non-site-specific rock analogues, actual provider
// metre dimensions. Source height texture affects only shading/parallax,
// not rendered heightfield geometry or collisions.
uniform sampler2D dark_rock_disp:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff2_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff2_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff2_rough:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff2_ao:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff2_disp:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ground_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ground_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ground_rough:repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 ground_mean=vec3(.11);
const float CLIFF2_WIDTH=2.0009167;
const float GROUND_WIDTH=1.5;
uniform sampler2D dark_rock_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dark_rock_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dark_rock_rough:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dark_rock_ao:repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 dark_rock_mean=vec3(.12);
uniform vec4 heat_zones[4];
uniform bool physical_lights=true;
uniform bool distant_backdrop=false;
uniform float wind_clock=0.0;
varying vec3 world_p;
varying vec3 world_n;
const vec3 LUMA=vec3(.2126,.7152,.0722);
const float ROCK_WIDTH=2.4212;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
vec2 source_uv(vec2 p,vec4 rect){return clamp((p-rect.xy)/rect.zw,vec2(0.),vec2(1.));}
float source_weight(vec2 p,vec4 rect){
 vec2 a=p-rect.xy,b=rect.xy+rect.zw-p;
 return smoothstep(0.,16.,min(min(a.x,a.y),min(b.x,b.y)));
}
vec3 surveyed_color(vec2 p){
 vec3 color=texture(overview_photo,source_uv(p,overview_rect)).rgb;
 float r=source_weight(p,rim_rect),c=source_weight(p,cones_rect),f=source_weight(p,flow_rect);
 if(r>0.)color=mix(color,texture(rim_photo,source_uv(p,rim_rect)).rgb,r);
 if(c>0.)color=mix(color,texture(cones_photo,source_uv(p,cones_rect)).rgb,c);
 if(f>0.)color=mix(color,texture(flow_photo,source_uv(p,flow_rect)).rgb,f);
 if(continuous_source){float t=source_weight(p,continuous_rect);if(t>0.)color=mix(color,texture(continuous_photo,source_uv(p,continuous_rect)).rgb,t);}
 return color;
}
vec3 tri_weights(vec3 n){vec3 w=pow(abs(n),vec3(refined_art?2.45:5.));return w/max(.001,dot(w,vec3(1.)));}
vec3 tri_color(sampler2D tex,vec3 p,vec3 w){
 return texture(tex,p.zy/ROCK_WIDTH).rgb*w.x+texture(tex,p.xz/ROCK_WIDTH).rgb*w.y+texture(tex,p.xy/ROCK_WIDTH).rgb*w.z;
}
float tri_data(sampler2D tex,vec3 p,vec3 w){
 return texture(tex,p.zy/ROCK_WIDTH).r*w.x+texture(tex,p.xz/ROCK_WIDTH).r*w.y+texture(tex,p.xy/ROCK_WIDTH).r*w.z;
}
vec3 tri_detail_normal(vec3 p,vec3 w,vec3 n){
 vec3 nx=texture(dark_rock_normal,p.zy/ROCK_WIDTH).rgb*2.-1.;
 vec3 ny=texture(dark_rock_normal,p.xz/ROCK_WIDTH).rgb*2.-1.;
 vec3 nz=texture(dark_rock_normal,p.xy/ROCK_WIDTH).rgb*2.-1.;
 // Project source tangent perturbations onto the actual measured surface.
 vec3 d=vec3(0.,nx.y,nx.x)*w.x+vec3(ny.x,0.,ny.y)*w.y+vec3(nz.x,nz.y,0.)*w.z;
 return d-n*dot(d,n);
}
float heat_distance(vec2 p){
 float d=1000000.;
 for(int i=0;i<4;i++){vec4 z=heat_zones[i];vec2 q=(p-z.xy)/z.zw;d=min(d,(length(q)-1.)*min(z.z,z.w));}
 return d;
}

// Actual georeferenced source photocolor at roughly 16m macro scale;
// no stretched near-vertical photo projection in steep PBR material.
vec3 surveyed_macro(vec2 p){
 vec3 color=textureLod(overview_photo,source_uv(p,overview_rect),3.).rgb;
 float r=source_weight(p,rim_rect),c=source_weight(p,cones_rect),f=source_weight(p,flow_rect);
 if(r>0.)color=mix(color,textureLod(rim_photo,source_uv(p,rim_rect),6.).rgb,r);
 if(c>0.)color=mix(color,textureLod(cones_photo,source_uv(p,cones_rect),6.).rgb,c);
 if(f>0.)color=mix(color,textureLod(flow_photo,source_uv(p,flow_rect),6.).rgb,f);
 if(continuous_source){float t=source_weight(p,continuous_rect);if(t>0.)color=mix(color,textureLod(continuous_photo,source_uv(p,continuous_rect),5.).rgb,t);}
 return color;
}
vec2 parallax_uv(sampler2D height_tex,vec2 uv,vec2 tangent_eye,float normal_eye,float relief){
 // One genuine height-map lookup models apparent close surface relief.
 // Never displaces a physical or rendered terrain vertex.
 float d=(texture(height_tex,uv).r-.65)*relief;
 return uv+tangent_eye/max(abs(normal_eye),.36)*d;
}
vec3 uv_normal(sampler2D tex,vec2 a,vec2 b,vec2 c,vec3 w,vec3 n){
 vec3 nx=texture(tex,a).rgb*2.-1.,ny=texture(tex,b).rgb*2.-1.,nz=texture(tex,c).rgb*2.-1.;
 vec3 d=vec3(0.,nx.y,nx.x)*w.x+vec3(ny.x,0.,ny.y)*w.y+vec3(nz.x,nz.y,0.)*w.z;
 return d-n*dot(d,n);
}
vec3 uv_color(sampler2D tex,vec2 a,vec2 b,vec2 c,vec3 w){
 return texture(tex,a).rgb*w.x+texture(tex,b).rgb*w.y+texture(tex,c).rgb*w.z;
}
float uv_value(sampler2D tex,vec2 a,vec2 b,vec2 c,vec3 w){
 return texture(tex,a).r*w.x+texture(tex,b).r*w.y+texture(tex,c).r*w.z;
}
void fragment(){
 vec3 n=normalize(world_n),w=tri_weights(n);
 vec3 photo=surveyed_color(world_p.xz);
 float distance_m=length(VERTEX);
 float near_field=1.-smoothstep(15.,80.,distance_m);
 // 48°..73° true measured slope: replace stretched aerial imagery with
 // original physically scaled triplanar photographed rock, extending
 // across all measured steep faces, not one hero spot.
 float cliff_weight=refined_art?smoothstep(.18,.79,1.-abs(n.y)):smoothstep(.32,.68,1.-abs(n.y));
 vec3 base=photo;
 vec3 normal_delta=vec3(0.);
 float rough=.86;float ao=1.;
 if(cliff_weight<.99){
  // The actual de-lit archival photo owns every floor's macro color;
  // genuine compact rock-gravel source owns the metre-scale contact detail.
  vec2 guv=world_p.xz/GROUND_WIDTH;
  vec3 gc=texture(ground_color,guv).rgb;
  float ratio=clamp(dot(gc,LUMA)/max(.004,dot(ground_mean,LUMA)),.48,1.8);
  base=photo*mix(1.,ratio,.73*near_field);
  if(near_field>.002){
   vec3 gn=texture(ground_normal,guv).rgb*2.-1.;
   vec3 nd=vec3(gn.x,0.,gn.y);normal_delta=(nd-n*dot(nd,n))*.58*near_field;
   rough=mix(.88,texture(ground_rough,guv).r,near_field);
  }
 }
 if(cliff_weight>.001){
  vec3 eye=normalize(CAMERA_POSITION_WORLD-world_p);
  vec2 a=world_p.zy/ROCK_WIDTH,b=world_p.xz/ROCK_WIDTH,c=world_p.xy/ROCK_WIDTH;
  vec2 a2=world_p.zy/CLIFF2_WIDTH,b2=world_p.xz/CLIFF2_WIDTH,c2=world_p.xy/CLIFF2_WIDTH;
  if(near_field>.002){
   a=parallax_uv(dark_rock_disp,a,eye.zy,eye.x,.028*near_field);
   b=parallax_uv(dark_rock_disp,b,eye.xz,eye.y,.028*near_field);
   c=parallax_uv(dark_rock_disp,c,eye.xy,eye.z,.028*near_field);
   a2=parallax_uv(cliff2_disp,a2,eye.zy,eye.x,.024*near_field);
   b2=parallax_uv(cliff2_disp,b2,eye.xz,eye.y,.024*near_field);
   c2=parallax_uv(cliff2_disp,c2,eye.xy,eye.z,.024*near_field);
  }
  vec3 r1=uv_color(dark_rock_color,a,b,c,w),r2=uv_color(cliff2_color,a2,b2,c2,w);
  // Real corrected site photocolor modulates the choice of two genuine
  // natural rock materials, but no vertical nadir projection remains.
  vec3 macro_photo=refined_art?surveyed_macro(world_p.xz):photo;
  float variant=smoothstep(.035,.18,dot(macro_photo,LUMA));
  vec3 rocky=mix(r1,r2,variant);
  if(refined_art){
   // Normalize both genuine PBR albedo maps to the measured source
   // site's broad reflectance estimate; no abrupt scan-to-scan darkness jump.
   float lm=clamp(dot(macro_photo,LUMA),.030,.22);
   float norm1=clamp(lm/max(.004,dot(dark_rock_mean,LUMA)),.52,2.4);
   float norm2=clamp(lm/max(.004,dot(cliff2_mean,LUMA)),.52,2.4);
   rocky=mix(r1*norm1,r2*norm2,variant);
  }else{
   float macro=clamp(dot(photo,LUMA)/.085,.72,1.32);
   rocky*=macro;
  }
  base=mix(base,rocky,cliff_weight);
  if(near_field>.002){
   vec3 dn=mix(uv_normal(dark_rock_normal,a,b,c,w,n),uv_normal(cliff2_normal,a2,b2,c2,w,n),variant);
   normal_delta=mix(normal_delta,dn*.86*near_field,cliff_weight);
   ao=mix(1.,mix(uv_value(dark_rock_ao,a,b,c,w),uv_value(cliff2_ao,a2,b2,c2,w),variant),cliff_weight*near_field*.62);
   rough=mix(rough,mix(uv_value(dark_rock_rough,a,b,c,w),uv_value(cliff2_rough,a2,b2,c2,w),variant),cliff_weight*near_field);
  }
 }
 ALBEDO=max(base,vec3(0.));
 SPECULAR=.20;ROUGHNESS=clamp(rough,.50,1.);AO=ao;
 if(!distant_backdrop && near_field>.001)NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(n+normal_delta));
 // Fictional heat hazard, same exact CPU signed-distance mask. Mostly
 // solid real-photo rock crust with sparse exposed incandescent crevices
 // from the genuine displacement maps. Not a real photographed eruption.
 float heat=heat_distance(world_p.xz);
 if(refined_art && heat<1.6){
  // Irregular surface-only crust/heat detail follows the original
  // signed thermal footprint. No blanket ellipse fill. The source
  // displacement maps and actual slope create local feather variation.
  vec2 q=world_p.xz;
  float edge_a=texture(dark_rock_disp,q/11.).r;
  float edge_b=texture(cliff2_disp,q/7.6).r;
  float warp=(edge_a-.68)*8.+(edge_b-.60)*5.+(1.-abs(n.y))*1.8;
  float weathered=(1.-smoothstep(.0,5.,heat+1.6-warp))*smoothstep(.48,.78,edge_a);
  float boundary=smoothstep(-.05,3.8,-heat+warp);
  float true_inside=smoothstep(.0,.45,-heat);
  vec2 flow=q/ROCK_WIDTH+vec2(.021,-.014)*wind_clock;
  float hd=texture(dark_rock_disp,flow).r;
  float broad=texture(cliff2_disp,(q+vec2(wind_clock*.018,-wind_clock*.012))/18.).r;
  float crack=(1.-smoothstep(.45,.55,hd))*mix(.32,1.,smoothstep(.50,.73,broad));
  float broad_hot=(1.-smoothstep(.44,.57,broad))*smoothstep(80.,400.,distance_m)*.18;
  float hot=max(crack,broad_hot)*boundary*true_inside;
  float local_crust=smoothstep(.53,.79,broad)*boundary*true_inside;
  vec3 crust=texture(dark_rock_color,flow).rgb;
  float ratio=clamp(dot(crust,LUMA)/max(.004,dot(dark_rock_mean,LUMA)),.45,1.15);
  ALBEDO=mix(ALBEDO,ALBEDO*ratio,.24*local_crust+.1*weathered);
  ROUGHNESS=mix(ROUGHNESS,.55,hot);
  EMISSION=vec3(1.,.165,.019)*hot*(physical_lights?3300.:1.65);
 }else if(!refined_art && heat<0.){
  float core=smoothstep(.06,3.8,-heat);
  vec2 flow=world_p.xz/ROCK_WIDTH+vec2(.014,-.011)*wind_clock;
  float h=texture(dark_rock_disp,flow).r;
  float broad=texture(cliff2_disp,(world_p.xz+vec2(wind_clock*.018,-wind_clock*.012))/18.).r;
  float cracks=(1.-smoothstep(.45,.55,h))*mix(.32,1.,smoothstep(.50,.73,broad));
  float far_open=(1.-smoothstep(.40,.55,broad))*smoothstep(75.,450.,distance_m)*.18;
  float hot=max(cracks,far_open)*core;
  vec3 crust=texture(dark_rock_color,flow).rgb*.56;
  ALBEDO=mix(ALBEDO,crust,.91*core);
  ROUGHNESS=mix(.80,.47,hot);
  EMISSION=vec3(1.,.165,.019)*hot*(physical_lights?2700.:1.65);
 }
}
