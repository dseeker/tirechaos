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
uniform bool survey_whole_ortho=false;
uniform bool survey_mapped_plateau_turf=false;
uniform bool survey_directional_strata=false;
// Native evidence-only: metric side-wall stochastic source patch sampling.
// Stable translated triangle patches; no arbitrary bedding rotation.
uniform bool survey_stochastic_wall_projection=false;
uniform sampler2D survey_whole_detail : filter_linear_mipmap, repeat_disable;
uniform sampler2D survey_whole_rgb : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray wall_color_height : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray wall_surface : filter_linear_mipmap_anisotropic, repeat_enable;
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
vec3 surface_frame_delta(vec3 n,vec3 tangent_axis,vec2 normal_xy){
 vec3 t=tangent_axis-n*dot(tangent_axis,n);
 float tl=length(t);if(tl<.001)return vec3(0.0);
 t/=tl;vec3 b=normalize(cross(n,t));
 return t*normal_xy.x+b*normal_xy.y;
}
// Same deterministic patch translation for every packed PBR map, and
// constant orientation: source bed direction and normal basis preserved.
vec2 wall_patch_offset(vec2 id,float layer){
 vec2 salt=vec2(23.17,71.39)*layer;
 return vec2(hash(id+salt+vec2(1.17,37.19)),hash(id+salt+vec2(91.23,7.53)));
}
void stochastic_wall_sample(vec2 uv,vec2 uv_dx,vec2 uv_dy,float layer,out vec4 color,out vec4 surface){
 // Equilateral triangular lattice in source metric-period coordinates.
 // Barycentric patches share the same vertex translations on both sides
 // of every edge, so no discontinuity or camera-relative pattern.
 vec2 q=vec2(uv.x-uv.y*.577350269,uv.y*1.154700538)/.92;
 vec2 cell=floor(q),f=fract(q);
 vec2 id0,id1,id2;vec3 bw;
 if(f.x+f.y<=1.0){
  id0=cell;id1=cell+vec2(1.0,0.0);id2=cell+vec2(0.0,1.0);
  bw=vec3(1.0-f.x-f.y,f.x,f.y);
 }else{
  id0=cell+vec2(1.0);id1=cell+vec2(0.0,1.0);id2=cell+vec2(1.0,0.0);
  bw=vec3(f.x+f.y-1.0,1.0-f.x,1.0-f.y);
 }
 vec3 weight=bw*bw;weight/=max(.001,weight.x+weight.y+weight.z);
 float footprint=max(length(uv_dx),length(uv_dy));
 // When one output pixel spans multiple patches, fade to the real scan
 // average. Prevent random patch interpolation from becoming shimmer.
 vec4 mean_color=textureLod(wall_color_height,vec3(.5,.5,layer),16.0);
 vec4 mean_surface=textureLod(wall_surface,vec3(.5,.5,layer),16.0);
 mean_surface.rg=vec2(.5);
 if(footprint>1.25){color=mean_color;surface=mean_surface;return;}
 vec2 a=uv+wall_patch_offset(id0,layer);
 vec2 b=uv+wall_patch_offset(id1,layer);
 vec2 c=uv+wall_patch_offset(id2,layer);
 // Explicit derivatives of original metric UV, never differentiating
 // discontinuous randomized offsets. All maps sample the same patches.
 vec4 ca=textureGrad(wall_color_height,vec3(a,layer),uv_dx,uv_dy);
 vec4 cb=textureGrad(wall_color_height,vec3(b,layer),uv_dx,uv_dy);
 vec4 cc=textureGrad(wall_color_height,vec3(c,layer),uv_dx,uv_dy);
 vec4 sa=textureGrad(wall_surface,vec3(a,layer),uv_dx,uv_dy);
 vec4 sb=textureGrad(wall_surface,vec3(b,layer),uv_dx,uv_dy);
 vec4 sc=textureGrad(wall_surface,vec3(c,layer),uv_dx,uv_dy);
 color=ca*weight.x+cb*weight.y+cc*weight.z;
 surface=sa*weight.x+sb*weight.y+sc*weight.z;
 // Bounded variance compensation on luminance only, preserving source
 // chroma. Not a full histogram transport or transformed normal maps.
 vec3 luminance=vec3(.2126,.7152,.0722);
 float lum=dot(color.rgb,luminance);float avg=dot(mean_color.rgb,luminance);
 float contrast=min(1.30,inversesqrt(max(.001,dot(weight,weight))));
 float compensated=clamp(avg+(lum-avg)*contrast,0.025,1.0);
 color.rgb*=clamp(mix(lum,compensated,.70)/max(.025,lum),.82,1.18);
 float filter_out=smoothstep(.32,1.25,footprint);
 color=mix(color,mean_color,filter_out);surface=mix(surface,mean_surface,filter_out);
}
vec3 limestone(vec3 c){float l=dot(c,vec3(.2126,.7152,.0722));return mix(c,l*vec3(1.02,1.00,.96),.68);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec2 p=world_p.xz;vec3 n=normalize(world_n);
 // Screen-space world derivatives before slope-dependent branching.
 vec3 dpdx=dFdx(world_p),dpdy=dFdy(world_p);
 if(survey_cliffs){
  // Original measured 2.5m post directional slopes, not a displacement
  // or invented fracture normal. Preserve actual coarse geometry too.
  vec2 source_uv=((p-vec2(-4212.0,-4200.0))/2.5+vec2(.5))/3361.0;
  vec3 source_n=normalize(texture(survey_source_normals,source_uv).rgb*2.0-1.0);
  float source_weight=mix(.32,.84,smoothstep(12.0,65.0,length(VERTEX)));
  if(survey_stochastic_wall_projection){
   float steep_geo=smoothstep(.15,.55,1.0-abs(n.y));
   source_weight=mix(source_weight,mix(.035,.68,smoothstep(35.0,180.0,length(VERTEX))),steep_geo);
  }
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
 // Shared geographic weights: never sample outside its footprint, never
 // project an aerial raster onto a vertical wall, and yield finer local
 // native20cm patch contrast. Actual data, not a directional light mask.
 vec2 petz_uv=(p-vec2(-127.1000009,-93.0001214))/204.8;
 vec2 santner_uv=(p-vec2(-434.3000009,-1577.8001214))/204.8;
 float petz_edge=min(min(petz_uv.x,petz_uv.y),min(1.0-petz_uv.x,1.0-petz_uv.y));
 float santner_edge=min(min(santner_uv.x,santner_uv.y),min(1.0-santner_uv.x,1.0-santner_uv.y));
 float seat=smoothstep(.42,.82,abs(n.y));
 float local_cover=survey_native_ortho?max(smoothstep(0.0,.04,petz_edge),smoothstep(0.0,.04,santner_edge)):0.0;
 vec2 whole_uv=(p+vec2(2560.0))/5120.0;
 float whole_edge=min(min(whole_uv.x,whole_uv.y),min(1.0-whole_uv.x,1.0-whole_uv.y));
 float whole_weight=smoothstep(0.0,.009,whole_edge)*seat*(1.0-local_cover);
 vec4 habitat=vec4(0.0);vec3 geo_color=vec3(.25);
 if(survey_art){
  habitat=texture(survey_habitat,geo_uv);geo_color=texture(survey_macro,geo_uv).rgb;
  if(survey_whole_ortho&&whole_edge>0.0){
   // Actual 1.25m registered whole-map RGB on nonvertical ground. A
   // positive mip bias leaves fine-scale contrast to the bounded scalar
   // source below. Constrain photographic shadow luminance relative to
   // its existing coarse geographic context, but retain real palette.
   vec3 measured=texture(survey_whole_rgb,whole_uv,1.15).rgb;
   float original_l=max(.035,dot(geo_color,vec3(.2126,.7152,.0722)));
   float measured_l=max(.025,dot(measured,vec3(.2126,.7152,.0722)));
   vec3 measured_chroma=clamp(measured/measured_l,vec3(.52),vec3(1.65));
   vec3 bounded=measured_chroma*clamp(measured_l,original_l*.62,original_l*1.48);
   geo_color=mix(geo_color,bounded,whole_weight*.88);
  }
  cliff=max(smoothstep(.08,.38,slope),(1.0-smoothstep(.03,.20,habitat.g))*smoothstep(.035,.18,slope));
  meadow=habitat.g*(1.0-smoothstep(.16,.42,slope))*(1.0-cliff);
  // Source-georegistered short meadow interpreted around the actual hut.
  // Local brown/grey rock stays exposed; no change to physical terrain.
  if(survey_mapped_plateau_turf&&survey_whole_ortho&&whole_edge>0.0){
   vec3 raw=texture(survey_whole_rgb,whole_uv,.1).rgb;
   vec3 rgb=pow(max(raw,vec3(0.0)),vec3(1.0/2.2));
   float patch=(1.0-smoothstep(105.0,180.0,length(p-vec2(-9.165953,505.55345))))*
    smoothstep(.035,.18,rgb.g-rgb.b)*(1.0-smoothstep(.10,.24,rgb.r-rgb.g))*smoothstep(.78,.93,abs(n.y));
   meadow=max(meadow,patch*.86);
  }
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
  col=mix(col,geo_color,far_mix*(survey_cliffs?(survey_whole_ortho?mix(.94,.72,cliff):.72):.89));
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
 if(survey_fractures&&!survey_directional_strata){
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
 float wall_ao=1.0;float wall_weight=0.0;
 if(survey_directional_strata&&abs(n.y)<(survey_stochastic_wall_projection?.91:.80)){
  // Directional wall material: vertical world y is bedding axis for both
  // exposed side projections. Avoid averaging a cliff with horizontal
  // ground projection. Strictly measured steep faces and mapped geology.
  float steep=survey_stochastic_wall_projection?smoothstep(.12,.49,1.0-abs(n.y)):smoothstep(.22,.62,1.0-abs(n.y));
  wall_weight=steep*(1.0-habitat.g*.70);
  float carbonate=1.0-smoothstep(.045,.19,abs(habitat.b-.25));
  vec2 side=pow(abs(n.xz),vec2(8.0));side/=max(.001,side.x+side.y);
  float far_wall=smoothstep(35.0,230.0,length(VERTEX));
  // Directional scanned strata provide surface layering. Avoid a
  // periodic artist bed-course mask: actual matched native views showed
  // it drew artificial horizontal masonry-like rings over the cliff.
  // Only mild continuous weathered mineral variation remains; no regular
  // cell boundaries, repeated hard joints or invented geographic cracks.
  float yy=world_p.y+noise(p*.0021)*11.0+noise(p*.012)*3.5;
  float weather_a=noise(vec2(yy*.010+noise(p*.004)*2.7,dot(p,vec2(.004,.006))));
  float weather_b=noise(vec2(yy*.027+noise(p*.008)*2.2,dot(p,vec2(.012,-.009))));
  float bedtone=mix(.86,1.12,weather_a*.65+weather_b*.35);
  float material_switch=smoothstep(.24,.74,noise(p*.006+vec2(19,5))* .72+noise(vec2(yy*.009,dot(p,vec2(.003,.004))))*.28);
  material_switch=mix(material_switch*.68, .68+material_switch*.23, 1.0-carbonate);
  // Real CC0 layered gray scan and jagged scan. Source albedo/height and
  // packed GL normal/roughness/AO arrays; separate independent mip chains.
  float sx=n.x>=0.0?1.0:-1.0;float sz=n.z>=0.0?1.0:-1.0;
  vec2 wall_x=vec2(-sx*world_p.z,yy);vec2 wall_z=vec2(sz*world_p.x,yy);
  vec2 warp2=vec2(noise(p*.021+vec2(8,3))-.5,noise(vec2(yy*.018,p.x*.009))-.5);
  // Align scanned dominant oblique mineral seam broadly subhorizontal;
  // nonperiodic horizontal offsets, unequal source scales and broad
  // geographic layer selection avoid synchronized obvious tile stripes.
  mat2 rotate_bed=mat2(vec2(.894,-.447),vec2(.447,.894));
  vec2 u0=rotate_bed*((wall_x+warp2*8.0)/vec2(24.0,17.0));
  vec2 v0=rotate_bed*((wall_z+warp2*8.0)/vec2(24.0,17.0));
  vec2 u1=(wall_x+warp2*11.0)/vec2(15.7,30.1)+vec2(.31,.77);
  vec2 v1=(wall_z+warp2*11.0)/vec2(15.7,30.1)+vec2(.67,.19);
  // Near projection retains texture source's real physical scale analogue;
  // separate far texture sample is an artistic landscape-scale material,
  // not a claim of actual 20m individual geological fractures.
  vec2 un0=rotate_bed*(wall_x/4.5);vec2 vn0=rotate_bed*(wall_z/4.5);
  vec2 un1=wall_x/2.4;vec2 vn1=wall_z/2.4;
  vec4 scan,surface;vec3 wall_normal;
  if(survey_stochastic_wall_projection){
   // Rock045 official 2.4m span. Rock038 source size undocumented;
   // retain its existing 4.5m authored wall-scale analogue. No anisotropic
   // 15-30m scratch inflation. Fixed bed rotation only on source0.
   vec2 px=vec2(-sx*world_p.z,world_p.y),pz=vec2(sz*world_p.x,world_p.y);
   vec2 dxx=vec2(-sx*dpdx.z,dpdx.y),dxy=vec2(-sx*dpdy.z,dpdy.y);
   vec2 dzx=vec2(sz*dpdx.x,dpdx.y),dzy=vec2(sz*dpdy.x,dpdy.y);
   vec4 cx0,cz0,cx1,cz1,sx0,sz0,sx1,sz1;
   stochastic_wall_sample(rotate_bed*(px/4.5),rotate_bed*(dxx/4.5),rotate_bed*(dxy/4.5),0.0,cx0,sx0);
   stochastic_wall_sample(rotate_bed*(pz/4.5),rotate_bed*(dzx/4.5),rotate_bed*(dzy/4.5),0.0,cz0,sz0);
   stochastic_wall_sample(px/2.4,dxx/2.4,dxy/2.4,1.0,cx1,sx1);
   stochastic_wall_sample(pz/2.4,dzx/2.4,dzy/2.4,1.0,cz1,sz1);
   scan=mix(mix(cx0,cz0,side.y),mix(cx1,cz1,side.y),material_switch);
   surface=mix(mix(sx0,sz0,side.y),mix(sx1,sz1,side.y),material_switch);
   vec2 nx0=transpose(rotate_bed)*(sx0.rg*2.0-1.0);vec2 nz0=transpose(rotate_bed)*(sz0.rg*2.0-1.0);
   vec2 wx=mix(nx0,sx1.rg*2.0-1.0,material_switch);vec2 wz=mix(nz0,sz1.rg*2.0-1.0,material_switch);
   wall_normal=surface_frame_delta(n,vec3(0.0,0.0,-sx),wx)*side.x+surface_frame_delta(n,vec3(sz,0.0,0.0),wz)*side.y;
   wall_normal*=mix(1.0,.38,smoothstep(90.0,350.0,length(VERTEX)));
  }else{
  vec4 c0=mix(texture(wall_color_height,vec3(u0,0.0)),texture(wall_color_height,vec3(v0,0.0)),side.y);
  vec4 c1=mix(texture(wall_color_height,vec3(u1,1.0)),texture(wall_color_height,vec3(v1,1.0)),side.y);
  vec4 cn0=mix(texture(wall_color_height,vec3(un0,0.0)),texture(wall_color_height,vec3(vn0,0.0)),side.y);
  vec4 cn1=mix(texture(wall_color_height,vec3(un1,1.0)),texture(wall_color_height,vec3(vn1,1.0)),side.y);
  scan=mix(mix(cn0,cn1,material_switch),mix(c0,c1,material_switch),far_wall);
  vec4 sx0=mix(texture(wall_surface,vec3(un0,0.0)),texture(wall_surface,vec3(u0,0.0)),far_wall);
  vec4 sz0=mix(texture(wall_surface,vec3(vn0,0.0)),texture(wall_surface,vec3(v0,0.0)),far_wall);
  vec4 sx1=mix(texture(wall_surface,vec3(un1,1.0)),texture(wall_surface,vec3(u1,1.0)),far_wall);
  vec4 sz1=mix(texture(wall_surface,vec3(vn1,1.0)),texture(wall_surface,vec3(v1,1.0)),far_wall);
  vec2 nx0=transpose(rotate_bed)*(sx0.rg*2.0-1.0);vec2 nz0=transpose(rotate_bed)*(sz0.rg*2.0-1.0);
  vec2 wx=mix(nx0,sx1.rg*2.0-1.0,material_switch);vec2 wz=mix(nz0,sz1.rg*2.0-1.0,material_switch);
  wall_normal=vec3(0,wx.y,-sx*wx.x)*side.x+vec3(sz*wz.x,wz.y,0)*side.y;
  surface=mix(mix(sx0,sz0,side.y),mix(sx1,sz1,side.y),material_switch);

  }
  float stone_l=dot(scan.rgb,vec3(.2126,.7152,.0722));
  vec3 stone=mix(scan.rgb,stone_l*vec3(.97,1.0,1.035),.76);
  // Local source displacement troughs and measured photographic albedo
  // encode real scan joints. No vertex displacement, no collider changes.
  float joint=(1.0-smoothstep(.16,.44,scan.a));
  stone*=mix(.80,1.10,carbonate)*mix(1.0,bedtone,carbonate*far_wall*.63)*mix(1.0,.76,joint);
  col=mix(col,stone,wall_weight*mix(.60,.90,far_wall));
  perturb=mix(perturb,wall_normal,wall_weight*.84);strength=mix(strength,.47,wall_weight);
  rough=mix(rough,surface.b,wall_weight);wall_ao=surface.a;
 }
 // The same whole-map registration and geographic mask is shared by
 // RGB macro color and bounded actual highpass, without local20cm overlap.
 if(survey_whole_ortho&&whole_edge>0.0){
  float scalar=texture(survey_whole_detail,whole_uv).r;
  col*=mix(1.0,clamp(1.0+(scalar-128.0/255.0)*.95,.82,1.18),whole_weight);
 }
 if(survey_native_ortho){
  // 20cm source pixel edges are exact geographic registration. Use only
  // the measured photo's lighting-suppressed local luminance detail on
  // horizontal/oblique measured ground. No vertical projection, geometric
  // displacement, edge clamp stretching, or false geographic rock faces.

  float patch_lum=1.0;
  if(petz_edge>0.0){float pixel=texture(survey_petz_detail,petz_uv).r;patch_lum=mix(1.0,clamp(1.0+(pixel-128.0/255.0)*1.8,.72,1.28),smoothstep(0.0,.04,petz_edge)*seat);}
  if(santner_edge>0.0){float pixel=texture(survey_santner_detail,santner_uv).r;patch_lum=mix(1.0,clamp(1.0+(pixel-128.0/255.0)*1.8,.72,1.28),smoothstep(0.0,.04,santner_edge)*seat);}
  col*=patch_lum;
 }
 perturb-=n*dot(perturb,n);
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*strength),0.0)).xyz);
 ALBEDO=col;ROUGHNESS=clamp(rough,.64,.98);SPECULAR=.23;METALLIC=0.0;
 // A small bounded material occlusion is not baked lighting/shadow stripes.
 AO=mix(mix(.88,1.0,grain),wall_ao,wall_weight*.83);
}
