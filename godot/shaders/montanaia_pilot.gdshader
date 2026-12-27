shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Actual geographically registered aerial evidence supplies landscape-scale
// distribution and color. Existing source-scanned PBR supplies local detail.
uniform sampler2D geo_palette:source_color,repeat_disable,filter_linear_mipmap;
uniform sampler2D geo_mask:repeat_disable,filter_linear_mipmap;
uniform sampler2D geo_detail:repeat_disable,filter_linear_mipmap;
uniform vec2 source_origin=vec2(-1370.,-467.);
uniform vec2 detail_origin=vec2(-210.,-201.);
uniform sampler2D scree_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scree_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scree_rough:repeat_enable,filter_linear_mipmap;
uniform sampler2D cliff_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff_rough:repeat_enable,filter_linear_mipmap;
uniform sampler2D meadow_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D meadow_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D meadow_rough:repeat_enable,filter_linear_mipmap;
uniform bool distant_backdrop=false;
// Optional native geographically registered 0.5m area-averaged DATA ratios from real 10cm RAFVG WCS.
// This is not a color texture: no sRGB/source_color hint and no raw photographed luminance.
// Local authentic source-scan material exemplars, not distant georeferenced imagery.
// Original photo contains baked light; only bounded relative detail enters current PBR.
uniform bool local_scan_material_enabled=false;
uniform sampler2D local_scan_east_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D local_scan_south_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D local_scan_east_normal:hint_normal,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D local_scan_south_normal:hint_normal,repeat_disable,filter_linear_mipmap_anisotropic;
uniform bool native_ortho_chroma_enabled=false;
uniform sampler2D native_ortho_chroma:repeat_disable,filter_linear_mipmap;
uniform vec2 native_ortho_origin=vec2(-570.,-467.);
uniform float native_ortho_extent=1200.;
uniform bool registered_source_collar=false; // only actual source join; ordinary terrain unchanged
varying vec3 world_p;
varying vec3 world_n;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);}
vec2 random_offset(vec2 id){return vec2(hash(id+vec2(8.7,2.1)),hash(id+vec2(31.3,17.2)))*19.;}
vec4 detile_color(sampler2D tex,vec2 uv){
 vec2 p=uv*.38;vec2 cell=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 vec2 dx=dFdx(uv),dy=dFdy(uv);
 vec4 a=textureGrad(tex,uv+random_offset(cell),dx,dy);
 vec4 b=textureGrad(tex,uv+random_offset(cell+vec2(1.,0.)),dx,dy);
 vec4 c=textureGrad(tex,uv+random_offset(cell+vec2(0.,1.)),dx,dy);
 vec4 d=textureGrad(tex,uv+random_offset(cell+vec2(1.,1.)),dx,dy);
 return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}
vec4 detile_normal(sampler2D tex,vec2 uv){
 vec2 p=uv*.38;vec2 cell=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 vec2 dx=dFdx(uv),dy=dFdy(uv);
 vec4 a=textureGrad(tex,uv+random_offset(cell),dx,dy);
 vec4 b=textureGrad(tex,uv+random_offset(cell+vec2(1.,0.)),dx,dy);
 vec4 c=textureGrad(tex,uv+random_offset(cell+vec2(0.,1.)),dx,dy);
 vec4 d=textureGrad(tex,uv+random_offset(cell+vec2(1.,1.)),dx,dy);
 return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}
vec4 detile_rough(sampler2D tex,vec2 uv){
 vec2 p=uv*.38;vec2 cell=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 vec2 dx=dFdx(uv),dy=dFdy(uv);
 vec4 a=textureGrad(tex,uv+random_offset(cell),dx,dy);
 vec4 b=textureGrad(tex,uv+random_offset(cell+vec2(1.,0.)),dx,dy);
 vec4 c=textureGrad(tex,uv+random_offset(cell+vec2(0.,1.)),dx,dy);
 vec4 d=textureGrad(tex,uv+random_offset(cell+vec2(1.,1.)),dx,dy);
 return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}
vec3 mirrored_scan_photo(sampler2D tex,vec2 uv){
 vec2 parity=mod(floor(uv),2.);vec2 orient=1.-2.*parity;vec2 f=fract(uv);
 return textureGrad(tex,mix(f,1.-f,parity),dFdx(uv)*orient,dFdy(uv)*orient).rgb;
}
vec2 mirrored_scan_normal(sampler2D tex,vec2 uv){
 vec2 parity=mod(floor(uv),2.);vec2 orient=1.-2.*parity;vec2 f=fract(uv);
 vec2 slope=textureGrad(tex,mix(f,1.-f,parity),dFdx(uv)*orient,dFdy(uv)*orient).rg*2.-1.;
 float border=min(min(f.x,f.y),min(1.-f.x,1.-f.y));
 return slope*orient*smoothstep(0.,.10,border);
}
vec3 local_photo(vec2 uv,float blend){
 return mix(mirrored_scan_photo(local_scan_east_photo,uv),mirrored_scan_photo(local_scan_south_photo,uv+vec2(.37,.63)),blend);
}
vec2 local_normal(vec2 uv,float blend){
 return mix(mirrored_scan_normal(local_scan_east_normal,uv),mirrored_scan_normal(local_scan_south_normal,uv+vec2(.37,.63)),blend);
}
vec3 mineral_grade(vec3 rgb,float chroma){float l=dot(rgb,vec3(.2126,.7152,.0722));return mix(vec3(l)*vec3(1.015,1.,.96),rgb,chroma);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec3 n=normalize(world_n);vec2 p=world_p.xz;float slope=1.-abs(n.y);
 vec2 uv=(p-source_origin)/2600.;vec3 evidence=texture(geo_mask,uv).rgb;
 float inside=step(0.,uv.x)*step(uv.x,1.)*step(0.,uv.y)*step(uv.y,1.);
 float confidence=evidence.b*inside;
 float vegetation=evidence.r/max(evidence.r+evidence.g,.01);
 float cliff=smoothstep(.12,.52,slope);
 float meadow=vegetation*(1.-smoothstep(.10,.45,slope))*confidence;
 // Missing optical data uses terrain-guided neutral existing PBR, no black or
 // fictitious aerial image. No new displacement or source-geology inference.
 float fallback_meadow=(1.-smoothstep(.025,.20,slope))*(1.-smoothstep(600.,1050.,world_p.y));
 meadow=mix(fallback_meadow,meadow,confidence);
 vec2 warp=vec2(noise(p*.035),noise(p*.048+vec2(12.,7.)))-.5;
 vec2 q=(p+warp*.9)/3.;vec2 guv=(p+warp*.6)/2.;
 vec3 w=pow(abs(n),vec3(3.5));w/=max(.001,w.x+w.y+w.z);
 vec3 v=world_p+vec3(warp.x,0.,warp.y)*1.4;
 vec2 cx=v.zy/8.1,cy=v.xz/8.1,cz=v.xy/8.1;
 vec3 sc=detile_color(scree_albedo,q).rgb;vec2 sn=detile_normal(scree_normal,q).xy*2.-1.;float sr=detile_rough(scree_rough,q).r;
 vec3 rock=detile_color(cliff_albedo,cx).rgb*w.x+detile_color(cliff_albedo,cy).rgb*w.y+detile_color(cliff_albedo,cz).rgb*w.z;
 float rough=detile_rough(cliff_rough,cx).r*w.x+detile_rough(cliff_rough,cy).r*w.y+detile_rough(cliff_rough,cz).r*w.z;
 vec2 nx=detile_normal(cliff_normal,cx).xy*2.-1.,ny=detile_normal(cliff_normal,cy).xy*2.-1.,nz=detile_normal(cliff_normal,cz).xy*2.-1.;
 vec3 cn=vec3(0.,nx.y,nx.x*sign(n.x))*w.x+vec3(ny.x,0.,ny.y)*w.y+vec3(nz.x*sign(n.z),nz.y,0.)*w.z;
 if(local_scan_material_enabled && cliff>.04){
   vec2 lx=v.zy/5.25,ly=v.xz/5.25,lz=v.xy/5.25;
   float blend=smoothstep(.22,.78,noise(p*.035));
   vec3 scan=local_photo(lx,blend)*w.x+local_photo(ly,blend)*w.y+local_photo(lz,blend)*w.z;
   const vec3 L=vec3(.2126,.7152,.0722);
   float lum=dot(scan,L);float old_lum=dot(rock,L);
   float detail=clamp(lum/mix(.08333055,.08228271,blend),.72,1.38);
   vec3 chroma=clamp(scan/max(lum,.012),vec3(.55),vec3(1.65));
   vec3 measured=chroma*(old_lum/max(dot(chroma,L),.01))*detail;
   rock=mix(rock,measured,.62);
   vec2 ax=local_normal(lx,blend),ay=local_normal(ly,blend),az=local_normal(lz,blend);
   vec3 real_n=vec3(0.,ax.y,ax.x*sign(n.x))*w.x+vec3(ay.x,0.,ay.y)*w.y+vec3(az.x*sign(n.z),az.y,0.)*w.z;
   cn=mix(cn,real_n,.72);
 }
 vec3 col=mix(sc,rock,cliff);vec3 perturb=mix(vec3(sn.x,0.,sn.y),cn,cliff);rough=mix(sr,rough,cliff);
 if(meadow>.01){vec3 grass=detile_color(meadow_albedo,guv).rgb;vec2 gn=detile_normal(meadow_normal,guv).xy*2.-1.;col=mix(col,grass,meadow);perturb=mix(perturb,vec3(gn.x,0.,gn.y),meadow);rough=mix(rough,detile_rough(meadow_rough,guv).r,meadow);}
 float distance_m=length(CAMERA_POSITION_WORLD-world_p);
 vec3 actual_palette=texture(geo_palette,uv).rgb;
 // Geographic optical hues are not measured intrinsic reflectance. Keep real
 // vegetation chroma; on mineral surfaces attenuate baked shadow/blue cast.
 actual_palette=mineral_grade(actual_palette,mix(.16,.76,vegetation));
 col=mix(mineral_grade(col,.19),col,meadow);
 float geo_luma=dot(actual_palette,vec3(.2126,.7152,.0722));
 vec3 scan_mean=mix(vec3(.30,.29,.26),vec3(.125,.18,.085),meadow);
 // At broad scale preserve genuine source chroma and physical elevation,
 // not a repeated metre-scale rock stamp. Local scan remains geometric detail.
 float macro_fade=smoothstep(42.,380.,distance_m);
 vec3 local_pbr=col;
 col=mix(col,scan_mean,macro_fade*.76);
 col*=mix(.88,1.10,noise(p*.012));
 // Strong registered macro palette on moderate slopes; source scanned
 // triplanar limestone is authoritative on near-vertical walls.
 float source_mix=confidence*(1.-.37*cliff)*mix(.17,.61,smoothstep(25.,280.,distance_m));
 col=mix(col,actual_palette,source_mix);
 float native_coverage=0.;
 if(native_ortho_chroma_enabled){
   vec2 nuv=(p-native_ortho_origin)/native_ortho_extent;
   float border=min(min(nuv.x,nuv.y),min(1.-nuv.x,1.-nuv.y));
   vec4 measured=texture(native_ortho_chroma,nuv);
   // Exact validity coverage from the source area averages, with an authored
   // bounded 24 m material transition at the independent source pack edge.
   // Shadow confidence is already encoded by neutralising the RGB ratios,
   // so even deep shade can use physically lit base scan colors, not baked shadows.
   native_coverage=measured.a*smoothstep(0.,.02,border);
   // Keep the genuine local triplanar scan albedo instead of flattening into
   // the old aerial image at long distances. The source macro data can tint
   // it but cannot manufacture rock relief or change light intensity.
   vec3 scan_base=mix(local_pbr,scan_mean,macro_fade*.48);
   scan_base*=mix(.88,1.10,noise(p*.012));
   vec3 ratio=mix(vec3(1.),measured.rgb*2.,mix(.85,.28,cliff));
   vec3 tint=scan_base*ratio;
   const vec3 L=vec3(.2126,.7152,.0722);
   tint*=dot(scan_base,L)/max(dot(tint,L),.00001);
   col=mix(col,tint,native_coverage);
 }
 vec2 duv=(p-detail_origin)/400.;float edge=clamp(min(min(duv.x,duv.y),min(1.-duv.x,1.-duv.y))/.045,0.,1.);
 float source_residual=(texture(geo_detail,duv).r-.5)*2.;col*=exp(source_residual*.10*edge*(1.-cliff)*smoothstep(4.,60.,distance_m)*(1.-native_coverage));
 ALBEDO=clamp(col,vec3(.025),vec3(.65));ROUGHNESS=clamp(rough,.63,.95);SPECULAR=.22;
 if(registered_source_collar){ALBEDO=mix(ALBEDO,COLOR.rgb,COLOR.a);ROUGHNESS=mix(ROUGHNESS,.95,COLOR.a);perturb*=1.-COLOR.a;}
 perturb-=n*dot(perturb,n);NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*.27*(1.-smoothstep(110.,850.,distance_m))),0.)).xyz);
}
