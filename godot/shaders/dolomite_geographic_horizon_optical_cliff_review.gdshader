shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Geographic relief from official DEM. Lowland/forest/rock/snow palette
// Default inferred palette; optional real ESA WorldCover class fractions.
// Class colours remain authored material proxies, not aerial photography.
uniform sampler2D regional_macro : source_color, filter_linear_mipmap,repeat_disable;
uniform bool has_regional_macro=false;
// Raw data, NOT source_color. Linear mip interpolation preserves class fractions.
uniform sampler2D landcover_a : filter_linear_mipmap,repeat_disable;
uniform sampler2D landcover_b : filter_linear_mipmap,repeat_disable;
uniform bool has_landcover=false;
// Exact southeast source mask. R interior-weight, G signed contrast around
// byte128, B measured-source slope/90, A paired known alpha. Not source_color.
// Generic licensed CC0 cliff scan analogue, NOT geographic limestone.
uniform sampler2D optical_cliff_mask : filter_linear_mipmap,repeat_disable;
uniform sampler2D optical_cliff_albedo : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D optical_cliff_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D optical_cliff_roughness : filter_linear_mipmap,repeat_enable;
varying vec3 world_p;
varying vec3 world_n;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 float el=world_p.y+900.0;float steep=1.0-abs(normalize(world_n).y);
 float zone=noise(world_p.xz*.00042)*.65+noise(world_p.xz*.0014+vec2(11.0,7.0))*.35;
 float forest=(1.0-smoothstep(1750.0,2250.0,el+190.0*(zone-.5)))*(1.0-smoothstep(.18,.48,steep));
 float rock=max(smoothstep(2050.0,2550.0,el+180.0*(zone-.5)),smoothstep(.20,.60,steep));
 float snow=smoothstep(2820.0,3290.0,el+120.0*(zone-.5))*(1.0-smoothstep(.35,.76,steep));
 vec3 meadow=mix(vec3(.20,.27,.12),vec3(.30,.34,.19),zone);
 vec3 woods=mix(vec3(.09,.15,.095),vec3(.16,.23,.13),zone);
 vec3 stone=mix(vec3(.34,.34,.315),vec3(.46,.45,.42),zone);
 vec3 albedo=mix(meadow,woods,forest);albedo=mix(albedo,stone,rock);albedo=mix(albedo,vec3(.70,.74,.77),snow*.85);
 if(has_landcover){
  // 1000² area cells, 80m each; row zero north, world +Z south.
  vec2 geo_uv=clamp((world_p.xz+vec2(40000.0))/80000.0,vec2(0.0),vec2(1.0));
  vec4 a=texture(landcover_a,geo_uv),b=texture(landcover_b,geo_uv);
  float count=dot(a,vec4(1.0))+dot(b,vec4(1.0));
  vec3 fir=vec3(.070,.114,.072), pasture=vec3(.23,.27,.12),crop=vec3(.30,.28,.16),built=vec3(.28,.26,.24);
  vec3 bare=vec3(.33,.32,.30),ice=vec3(.68,.73,.77),water=vec3(.04,.085,.12),wetland=vec3(.12,.19,.12);
  vec3 mapped=(a.r*fir+a.g*pasture+a.b*crop+a.a*built+b.r*bare+b.g*ice+b.b*water+b.a*wetland)/max(count,.0001);
  // Gently shade class variation without inventing spatial land use.
  mapped*=.88+.24*zone;
  float transition=smoothstep(4600.0,5600.0,max(abs(world_p.x),abs(world_p.z)));
  albedo=mix(albedo,mapped,transition*clamp(count,0.0,1.0));
 }
 if(has_regional_macro){
  float seam=1.0-smoothstep(4180.0,5300.0,max(abs(world_p.x),abs(world_p.z)));
  vec2 cuv=clamp((world_p.xz-vec2(-4213.25,-4201.25))/8402.5,vec2(0.0),vec2(1.0));
  albedo=mix(albedo,texture(regional_macro,cuv).rgb,seam*.88);
 }
 float material_roughness=.96;
 // Explicit registered source coverage; never expand/clamp to adjacent
 // geography, never give material weight to unknown or unclassified pixels.
 vec2 optical_uv=world_p.xz/6400.0;
 if(all(greaterThanEqual(optical_uv,vec2(0.0))) && all(lessThan(optical_uv,vec2(1.0))) && max(world_p.x,world_p.z)>4160.0){
  ivec2 optical_pixel=ivec2(floor(optical_uv*1024.0));
  vec4 source_class=texelFetch(optical_cliff_mask,optical_pixel,0);
  // Raw validity and actual candidate gate are deliberately nearest source
  // posts; smoothed texture cannot leak across a missing/shadow boundary.
  if(source_class.a>.999 && source_class.r>0.0){
   vec4 optical=texture(optical_cliff_mask,optical_uv);
   float source_slope=source_class.b*90.0;
   float cliff_weight=min(source_class.r,optical.r)*smoothstep(30.0,52.0,source_slope);
   if(cliff_weight>0.0){
    // True existing scanned material at its documented 5.7m metric scale.
    // Axis-oriented tangent frames avoid a fake vertical photo stretch.
    vec3 n=normalize(world_n);
    vec3 w=pow(abs(n),vec3(4.0));w/=max(.001,w.x+w.y+w.z);
    float sx=n.x>=0.0?1.0:-1.0,sy=n.y>=0.0?1.0:-1.0,sz=n.z>=0.0?1.0:-1.0;
    vec2 ux=vec2(-sx*world_p.z,world_p.y)/5.7;
    vec2 uy=vec2(world_p.x,-sy*world_p.z)/5.7;
    vec2 uz=vec2(sz*world_p.x,world_p.y)/5.7;
    vec3 scan=texture(optical_cliff_albedo,ux).rgb*w.x+texture(optical_cliff_albedo,uy).rgb*w.y+texture(optical_cliff_albedo,uz).rgb*w.z;
    // Existing scan art treatment: muted neutral cliff analogue. NOT an
    // inferred geographic lithology or actual measured reflectance.
    float scan_lum=dot(scan,vec3(.2126,.7152,.0722));
    vec3 neutral_scan=mix(scan,scan_lum*vec3(1.02,1.00,.96),.68);
    float contrast=clamp((optical.g*255.0-128.0)/127.0,-1.0,1.0)*.065;
    albedo=mix(albedo,neutral_scan*(1.0+contrast),cliff_weight*.75);
    float scan_rough=texture(optical_cliff_roughness,ux).r*w.x+texture(optical_cliff_roughness,uy).r*w.y+texture(optical_cliff_roughness,uz).r*w.z;
    material_roughness=mix(.96,clamp(scan_rough,.65,1.0),cliff_weight);
    vec2 nx=texture(optical_cliff_normal,ux).xy*2.0-1.0;
    vec2 ny=texture(optical_cliff_normal,uy).xy*2.0-1.0;
    vec2 nz=texture(optical_cliff_normal,uz).xy*2.0-1.0;
    vec3 detail=vec3(0.0,nx.y,-sx*nx.x)*w.x+vec3(ny.x,0.0,-sy*ny.y)*w.y+vec3(sz*nz.x,nz.y,0.0)*w.z;
    detail-=n*dot(n,detail);
    // Bounded material microfacet only. Existing real slope/collision
    // remain untouched, no invented fracture/displacement/geometry.
    vec3 shaded_n=normalize(n+detail*.35*cliff_weight);
    NORMAL=normalize((VIEW_MATRIX*vec4(shaded_n,0.0)).xyz);
   }
  }
 }
 ALBEDO=albedo;ROUGHNESS=material_roughness;SPECULAR=.08;
}
