shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Three existing CC0 photographic PBR sets, nine samplers across renderers.
// Metrics from Poly Haven 1K px/cm: 3m rocky ground, 5.7m cliff, 2m turf.
// No displacement or collision changes. Scan color is source-color, data linear.
uniform sampler2D scree_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D meadow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow_rough : filter_linear_mipmap, repeat_enable;
uniform bool distant_backdrop=false;
uniform bool regional_scale=false;
uniform bool alpine_art=false;
uniform bool strata_art=false;
uniform bool survey_terrain=false;
uniform bool survey_art=false;
uniform bool survey_cliffs=false;
// Native opt-in: white vertex marker keeps the measured source blend;
// authored interior fracture vertices may expose individual mesh normals.
uniform bool survey_facet_normals=false;
uniform bool survey_fractures=false;
uniform bool survey_native_ortho=false;
uniform sampler2D survey_petz_detail : filter_linear_mipmap, repeat_disable;
uniform sampler2D survey_santner_detail : filter_linear_mipmap, repeat_disable;
uniform sampler2D survey_source_normals : filter_linear_mipmap, repeat_disable;
uniform sampler2D survey_macro : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D survey_habitat : filter_linear_mipmap, repeat_disable;
uniform float survey_datum_m=0.0;
uniform float wind_clock=0.0;
varying vec3 world_p;
varying vec3 world_n;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
vec3 limestone(vec3 c){float l=dot(c,vec3(.2126,.7152,.0722));return mix(c,l*vec3(1.02,1.00,.96),.68);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec2 p=world_p.xz;vec3 n=normalize(world_n);
 if(survey_cliffs){
  // Original measured 2.5m post directional slopes, not a displacement
  // or invented fracture normal. Preserve actual coarse geometry too.
  vec2 source_uv=((p-vec2(-4212.0,-4200.0))/2.5+vec2(.5))/3361.0;
  vec3 source_n=normalize(texture(survey_source_normals,source_uv).rgb*2.0-1.0);
  float source_weight=mix(.32,.84,smoothstep(12.0,65.0,length(VERTEX)));
  if(survey_facet_normals)source_weight*=clamp(COLOR.r,.35,1.0);
  n=normalize(mix(n,source_n,source_weight));
 }
 float slope=1.0-abs(n.y);
 // No tightly regular sinusoidal stripes. Coherent talus and vegetation mosaics over metres and hundreds of metres.
 float field=noise(p*.009)*.60+noise(p*.026+vec2(8.7,12.4))*.40;
 float grain=noise(p*.12)*.64+noise(p*.32+vec2(1.9,6.1))*.36;
 float macro=noise(p*.0018+vec2(10.1,4.7))*.55+noise(p*.0065)*.45;
 float lowland=survey_terrain?1.0-smoothstep(1700.0,2350.0,world_p.y+survey_datum_m):(regional_scale?1.0-smoothstep(220.0,720.0,world_p.y):1.0-smoothstep(15.0,60.0,world_p.y));
 float cliff=smoothstep(.075,.29,slope+.15*(field-.5));
 cliff=max(cliff,smoothstep(.68,.89,field+macro*.18)*(.42+.40*(1.0-lowland)));
 float meadow=smoothstep(.38,.73,field*.75+grain*.25)*(1.0-smoothstep(.035,.22,slope));
 meadow*=mix(.12,.93,lowland)*(1.0-cliff);
 vec2 geo_uv=(p-vec2(-4213.25,-4201.25))/8402.5;
 vec4 habitat=vec4(0.0);vec3 geo_color=vec3(.25);
 if(survey_art){
  habitat=texture(survey_habitat,geo_uv);geo_color=texture(survey_macro,geo_uv).rgb;
  cliff=max(smoothstep(.08,.38,slope),(1.0-smoothstep(.03,.20,habitat.g))*smoothstep(.035,.18,slope));
  meadow=habitat.g*(1.0-smoothstep(.16,.42,slope))*(1.0-cliff);
 }
 // Rotated secondary sample, minor coordinate warp, continuous blend.
 mat2 rot=mat2(vec2(.629,.777),vec2(-.777,.629));
 vec2 warp=vec2(noise(p*.038),noise(p*.042+vec2(21.3,9.4)))-.5;
 vec2 q=(p+warp*.9)/3.0;
 vec2 q2=rot*q+vec2(.31,.77);
 float mix_scan=smoothstep(.20,.80,noise(p*.088+vec2(2.4,8.1)));
 vec3 sc=mix(texture(scree_albedo,q).rgb,texture(scree_albedo,q2).rgb,mix_scan);
 vec2 sn=mix(texture(scree_normal,q).xy*2.0-1.0,transpose(rot)*(texture(scree_normal,q2).xy*2.0-1.0),mix_scan);
 float sr=mix(texture(scree_rough,q).r,texture(scree_rough,q2).r,mix_scan);
 // Full world XYZ triplanar on cliffs: no vertical smearing or concentric contour bands.
 vec3 w=pow(abs(n),vec3(4.0));w/=max(.001,w.x+w.y+w.z);
 vec2 cx=world_p.zy/5.7,cy=world_p.xz/5.7,cz=world_p.xy/5.7;
 vec3 cc=texture(cliff_albedo,cx).rgb*w.x+texture(cliff_albedo,cy).rgb*w.y+texture(cliff_albedo,cz).rgb*w.z;
 float cr=texture(cliff_rough,cx).r*w.x+texture(cliff_rough,cy).r*w.y+texture(cliff_rough,cz).r*w.z;
 vec2 nx=texture(cliff_normal,cx).xy*2.0-1.0,ny=texture(cliff_normal,cy).xy*2.0-1.0,nz=texture(cliff_normal,cz).xy*2.0-1.0;
 vec3 cn=vec3(0,nx.y,nx.x)*w.x+vec3(ny.x,0,ny.y)*w.y+vec3(nz.x,nz.y,0)*w.z;
 vec3 col=mix(limestone(sc),limestone(cc),cliff);
 vec3 perturb=mix(vec3(sn.x,0,sn.y),cn,cliff);
 float rough=mix(sr,cr,cliff);
 if(meadow>.01){
  vec2 guv=(p+warp*.6)/2.0;
  vec3 gc=texture(meadow_albedo,guv).rgb;
  float gl=dot(gc,vec3(.2126,.7152,.0722));
  // The actual leafy-grass scan contains hay and leaves; cool its
  // dry warm average toward muted alpine olive without changing its detail.
  gc=mix(gc,gl*vec3(.75,1.09,.57),.63);
  vec2 gn=texture(meadow_normal,guv).xy*2.0-1.0;
  col=mix(col,gc,meadow);perturb=mix(perturb,vec3(gn.x,0,gn.y),meadow);rough=mix(rough,texture(meadow_rough,guv).r,meadow);
 }
 // Climate-scale albedo contrast remains visible across kilometre-scale ridges,
 // whilst genuine scanned micro detail fades to mip-filtered average naturally.
 col*=mix(.66,1.12,macro*.65+field*.35);
 if(alpine_art){
  // Measured near scan scale remains intact. Deliberately separate regional
  // area-average macro variation from repeating near texel patterns.
  float far_mix=smoothstep(48.0,220.0,length(VERTEX));
  vec2 broad_uv=rot*(p+warp*17.0)/21.0;
  vec2 broad_uv2=vec2(.833*broad_uv.x-.553*broad_uv.y,.553*broad_uv.x+.833*broad_uv.y)+vec2(.41,.19);
  float broad_blend=smoothstep(.15,.85,noise(p*.013+vec2(8.0,14.4)));
  vec3 sc_far=mix(texture(scree_albedo,broad_uv).rgb,texture(scree_albedo,broad_uv2).rgb,broad_blend);
  vec3 cc_far=texture(cliff_albedo,world_p.zy/19.0).rgb*w.x+texture(cliff_albedo,world_p.xz/19.0).rgb*w.y+texture(cliff_albedo,world_p.xy/19.0).rgb*w.z;
  vec3 gc_far=mix(texture(meadow_albedo,broad_uv).rgb,texture(meadow_albedo,broad_uv2).rgb,broad_blend);
  float gl=dot(gc_far,vec3(.2126,.7152,.0722));
  gc_far=mix(gc_far,gl*vec3(.79,1.03,.65),.74)*.83;
  vec3 far_col=mix(mix(limestone(sc_far),limestone(cc_far),cliff),gc_far,meadow);
  far_col*=mix(.70,1.11,macro*.65+field*.35);
  col=mix(col,far_col,far_mix);
  // Gently warped sub-horizontal carbonate bed color on exposed slopes;
  // irregular thickness and continuous erosion, not hard periodic stripes.
  float bedding_y=world_p.y+.039*p.x-.029*p.y+noise(p*.0038)*16.0;
  float bedding=noise(vec2(bedding_y/14.0,dot(p,vec2(.71,.42))/190.0));
  float bedding_mask=survey_terrain?0.0:cliff*(1.0-lowland*.65);
  col*=mix(1.0,mix(.79,1.17,bedding),bedding_mask*.82);
  col*=mix(1.0,.90,meadow);
  if(strata_art){
   // At landscape distances, reject periodically tiled close-up photos
   // entirely in favor of their real area-average PBR color with broad
   // nonperiodic terrain fields. Keep scanned detail at the actual tire.
   float deep_far=smoothstep(115.0,530.0,length(VERTEX));
   vec3 sc_avg=limestone(textureLod(scree_albedo,vec2(.5),16.0).rgb);
   vec3 cc_avg=limestone(textureLod(cliff_albedo,vec2(.5),16.0).rgb);
   vec3 gc_avg=textureLod(meadow_albedo,vec2(.5),16.0).rgb;
   float g_avg=dot(gc_avg,vec3(.2126,.7152,.0722));
   gc_avg=mix(gc_avg,g_avg*vec3(.79,1.03,.65),.74)*.77;
   vec2 drift_uv=vec2(noise(p*.0019),noise(p*.0023+vec2(4.0,8.0)))-.5;
   float weather=noise((p+drift_uv*190.0)*.0042)*.62+noise(rot*p*.0016+vec2(10.0,7.0))*.38;
   vec3 distant=mix(mix(sc_avg,cc_avg,cliff),gc_avg,meadow);
   distant*=mix(.69,1.10,weather);
   distant*=mix(1.0,mix(.82,1.14,bedding),bedding_mask*.70);
   col=mix(col,distant,deep_far);
  }
 }
 if(survey_art){
  // Geographic atlas governs macro material variation, not baked lighting.
  // The actual near slope PBR remains physical and preserves real scale.
  float far_mix=smoothstep(30.0,260.0,length(VERTEX));
  float geo_l=max(.045,dot(geo_color,vec3(.2126,.7152,.0722)));
  vec3 chroma=clamp(geo_color/geo_l,vec3(.63),vec3(1.5));
  col*=mix(vec3(1.0),chroma,.32);
  col=mix(col,geo_color,far_mix*(survey_cliffs?.72:.89));
  if(survey_cliffs){
   // On actual steep limestone faces, retain the photographed mineral
   // scan and high-contrast ground-source tint rather than replacing it
   // with flat far atlas average. Deep dark vegetation remains geometric.
   vec3 cliff_macro=limestone(texture(cliff_albedo,world_p.zy/27.0).rgb*w.x+texture(cliff_albedo,world_p.xz/27.0).rgb*w.y+texture(cliff_albedo,world_p.xy/27.0).rgb*w.z);
   col=mix(col,mix(geo_color,cliff_macro,.55),cliff*far_mix*.58);
   // Calibrated against actual reference appearance, retain neutral grey
   // carbonate and darker mapped woodland instead of washed chalk.
   col*=mix(1.0,.65,cliff*far_mix*.9);
   col*=mix(vec3(1.0),vec3(.94,.97,1.04),cliff*.35);
   col*=mix(1.0,.52,smoothstep(.15,.55,habitat.r));
  }
  // No geometric displacement or fake sun-direction color.
 }
 float detail=1.0-smoothstep(14.0,95.0,length(VERTEX));
 float strength=mix(.09,.49,detail)*(distant_backdrop?.42:1.0);
 if(survey_fractures){
  // Measured macro DTM slopes remain untouched. Existing real CC0 rock
  // face scan has photographed fractures. Two independently warped
  // scales retain that actual material contrast at landscape distances,
  // where conventional close-scale mip averages otherwise erase it.
  // Artistic material analogue, NOT geographic fracture reconstruction.
  float far_surface=smoothstep(42.0,240.0,length(VERTEX))*cliff;
  vec3 wp=world_p+vec3(noise(world_p.xz*.011)*7.0,noise(world_p.xy*.016+vec2(4,8))*4.0,noise(world_p.zy*.013)*7.0);
  vec2 fx=wp.zy/13.7,fy=wp.xz/13.7,fz=wp.xy/13.7;
  vec2 fx2=wp.zy/23.1+vec2(.31,.17),fy2=wp.xz/23.1+vec2(.73,.51),fz2=wp.xy/23.1+vec2(.12,.83);
  float fb=smoothstep(.15,.83,noise(p*.019+vec2(17,2)));
  vec3 fa=mix(texture(cliff_albedo,fx).rgb,texture(cliff_albedo,fx2).rgb,fb)*w.x+mix(texture(cliff_albedo,fy).rgb,texture(cliff_albedo,fy2).rgb,fb)*w.y+mix(texture(cliff_albedo,fz).rgb,texture(cliff_albedo,fz2).rgb,fb)*w.z;
  vec3 avg=textureLod(cliff_albedo,vec2(.5),16.0).rgb;
  float ratio=dot(fa,vec3(.2126,.7152,.0722))/max(.02,dot(avg,vec3(.2126,.7152,.0722)));
  col*=mix(1.0,clamp(ratio,.46,1.42),far_surface*.74);
  vec2 mnx=mix(texture(cliff_normal,fx).xy,texture(cliff_normal,fx2).xy,fb)*2.0-1.0;
  vec2 mny=mix(texture(cliff_normal,fy).xy,texture(cliff_normal,fy2).xy,fb)*2.0-1.0;
  vec2 mnz=mix(texture(cliff_normal,fz).xy,texture(cliff_normal,fz2).xy,fb)*2.0-1.0;
  vec3 macro_cn=vec3(0,mnx.y,mnx.x)*w.x+vec3(mny.x,0,mny.y)*w.y+vec3(mnz.x,mnz.y,0)*w.z;
  perturb=mix(perturb,macro_cn,far_surface*.72);
  strength=mix(strength,.38,far_surface);
 }
 if(survey_native_ortho){
  // 20cm source pixel edges are exact geographic registration. Use only
  // the measured photo's lighting-suppressed local luminance detail on
  // horizontal/oblique measured ground. No vertical projection, geometric
  // displacement, edge clamp stretching, or false geographic rock faces.
  vec2 petz_uv=(p-vec2(-127.1000009,-93.0001214))/204.8;
  vec2 santner_uv=(p-vec2(-434.3000009,-1577.8001214))/204.8;
  float petz_edge=min(min(petz_uv.x,petz_uv.y),min(1.0-petz_uv.x,1.0-petz_uv.y));
  float santner_edge=min(min(santner_uv.x,santner_uv.y),min(1.0-santner_uv.x,1.0-santner_uv.y));
  float seat=smoothstep(.42,.82,abs(n.y));
  float patch_lum=1.0;
  if(petz_edge>0.0){float pixel=texture(survey_petz_detail,petz_uv).r;patch_lum=mix(1.0,clamp(1.0+(pixel-128.0/255.0)*1.8,.72,1.28),smoothstep(0.0,.04,petz_edge)*seat);}
  if(santner_edge>0.0){float pixel=texture(survey_santner_detail,santner_uv).r;patch_lum=mix(1.0,clamp(1.0+(pixel-128.0/255.0)*1.8,.72,1.28),smoothstep(0.0,.04,santner_edge)*seat);}
  col*=patch_lum;
 }
 perturb-=n*dot(perturb,n);
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*strength),0.0)).xyz);
 ALBEDO=col;ROUGHNESS=clamp(rough,.64,.98);SPECULAR=.23;METALLIC=0.0;
 // A small bounded material occlusion is not baked lighting/shadow stripes.
 AO=mix(.88,1.0,grain);
}
