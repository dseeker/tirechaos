shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Exact C source data: floating native classes, native elevation, same
// polygon support, authored recipe IDs, actual field weights and source macro.
// No other location's landcover atlas or periodic earth mask.
uniform sampler2D c_source_atlas:filter_nearest,repeat_disable;
// Separate *visual* exterior-only data. All original near source and metric PBR remain.
uniform sampler2D c_apron_source:filter_nearest,repeat_disable;
uniform sampler2D c_apron_water_classes:filter_nearest,repeat_disable;
uniform bool c_apron_wbm_active=false;
const vec2 APRON_LO=vec2(-1376.,-1552.);
const vec2 APRON_HI=vec2(1608.,1440.);
const vec2 APRON_MACRO_FIRST=vec2(-1375.,-1545.);
ivec2 apron_post(ivec2 q){
 if(any(lessThan(q,ivec2(0)))||any(greaterThanEqual(q,ivec2(1493,1497))))return ivec2(0);
 ivec4 v=ivec4(round(texelFetch(c_apron_source,q,0)*255.));
 return ivec2(v.r,v.g+v.b*256+v.a*65536);
}
ivec2 apron_nearest(vec2 p){
 if(any(lessThan(p,APRON_LO))||any(greaterThan(p,APRON_HI)))return ivec2(0);
 return apron_post(ivec2(floor((p-APRON_LO)*.5+.5)));
}
ivec2 apron_support(vec2 p){
 if(any(lessThan(p,APRON_LO))||any(greaterThanEqual(p,APRON_HI)))return ivec2(0);
 ivec2 q=ivec2(floor((p-APRON_LO)*.5));ivec2 a=apron_post(q);
 if(a.x<=0||a.y<=0||any(notEqual(a,apron_post(q+ivec2(1,0))))||any(notEqual(a,apron_post(q+ivec2(0,1))))||any(notEqual(a,apron_post(q+ivec2(1)))))return ivec2(0);
 return a;
}
vec4 apron_macro_sample(ivec2 q,ivec2 owner){
 if(any(lessThan(q,ivec2(0)))||any(greaterThanEqual(q,ivec2(299))))return vec4(0.);
 if(any(notEqual(apron_support(APRON_MACRO_FIRST+vec2(q)*10.),owner)))return vec4(0.);
 vec4 v=texelFetch(c_apron_source,q+ivec2(0,1497),0);
 return vec4(v.rgb*v.a,v.a);
}
float apron_edge_weight(vec2 p,float outside,ivec2 owner){
 if(owner.x==0||owner.y==0)return 0.;
 vec2 e=min(p-APRON_LO,APRON_HI-p);
 return smoothstep(0.,64.,outside)*smoothstep(0.,64.,min(e.x,e.y));
}

uniform vec2 c_pond_levels=vec2(-999.);
uniform bool distant_backdrop=false;
uniform float wind_clock=0.;
uniform sampler2D c_color_0:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_normal_0:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_orm_0:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_color_1:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_normal_1:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_orm_1:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_color_2:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_normal_2:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_orm_2:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_color_3:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_normal_3:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_orm_3:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_color_4:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_normal_4:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_orm_4:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_color_5:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_normal_5:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_orm_5:repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 world_p;
varying vec3 world_n;
const vec2 C_MIN=vec2(-160.,-480.);
const vec2 C_MAX=vec2(1280.,480.);
const int C_CELL_Y=481;
const int C_FIELD_Y=961;
const int C_MACRO_Y=1082;
const vec3 SPECTRAL_REF=vec3(.05874458,.34218358395989973,.23765169201001113);
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
mat2 rot(float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));}
bool grass_class(int c){return c==1 || c==8 || c==12 || c==22;}
vec4 c_post(ivec2 q){return texelFetch(c_source_atlas,clamp(q,ivec2(0),ivec2(720,480)),0);}
vec4 c_cell(ivec2 q){
 if(any(lessThan(q,ivec2(0))) || any(greaterThanEqual(q,ivec2(720,480))))return vec4(0.);
 return texelFetch(c_source_atlas,q+ivec2(0,C_CELL_Y),0);
}
vec3 c_field(ivec2 q){return texelFetch(c_source_atlas,clamp(q,ivec2(0),ivec2(180,120))+ivec2(0,C_FIELD_Y),0).rgb;}
vec3 c_field_weights(vec2 p){
 vec2 f=clamp((p-C_MIN)/8.,vec2(0.),vec2(180.,120.));
 ivec2 i=ivec2(floor(f));vec2 u=fract(f);
 return mix(mix(c_field(i),c_field(i+ivec2(1,0)),u.x),mix(c_field(i+ivec2(0,1)),c_field(i+ivec2(1,1)),u.x),u.y);
}
float c_native_height(ivec2 cell,vec2 f){
 float a=c_post(cell).g,b=c_post(cell+ivec2(1,0)).g,c=c_post(cell+ivec2(0,1)).g,d=c_post(cell+ivec2(1,1)).g;
 return f.x+f.y<=1.?a+(b-a)*f.x+(c-a)*f.y:d+(c-d)*(1.-f.x)+(b-d)*(1.-f.y);
}
vec3 spectral_rgb(float luma,float gcontrast,float bluefraction){
 float b=bluefraction;
 vec3 fractions=vec3((1.-b)*(1.-gcontrast)*.5,(1.-b)*(1.+gcontrast)*.5,b);
 return fractions*luma/max(.00001,dot(fractions,vec3(.2126,.7152,.0722)));
}
vec4 macro_sample(ivec2 q,int source_class,int source_oid){
 if(any(lessThan(q,ivec2(0))) || any(greaterThanEqual(q,ivec2(144,96))))return vec4(0.);
 // Macro texel center world p=C_MIN+5+10*q. Use the same exact native
 // support cell as the geographic source authority; no interpolation
 // across distinct source polygons, missing data or non-grass classes.
 ivec2 cell=ivec2(floor((vec2(5.)+vec2(q)*10.)/2.));
 vec4 support=c_cell(cell);
 if(int(round(support.r))!=source_class || int(round(support.a))!=source_oid)return vec4(0.);
 vec4 v=texelFetch(c_source_atlas,q+ivec2(0,C_MACRO_Y),0);
 return vec4(v.rgb*v.a,v.a);
}
vec4 c_macro(vec2 p,int source_class,int source_oid){
 vec2 q=(p-(C_MIN+vec2(5.)))/10.;
 ivec2 i=ivec2(floor(q));vec2 f=fract(q);
 vec4 value=mix(mix(macro_sample(i,source_class,source_oid),macro_sample(i+ivec2(1,0),source_class,source_oid),f.x),mix(macro_sample(i+ivec2(0,1),source_class,source_oid),macro_sample(i+ivec2(1,1),source_class,source_oid),f.x),f.y);
 if(value.a<=.00001)return vec4(1.,1.,1.,0.);
 vec3 signal=clamp(value.rgb/value.a*2.-1.,vec3(-1.),vec3(1.));
 vec3 raw=spectral_rgb(SPECTRAL_REF.x*exp2(signal.r),SPECTRAL_REF.y+signal.g*.16,SPECTRAL_REF.z+signal.b*.10);
 vec3 reference=spectral_rgb(SPECTRAL_REF.x,SPECTRAL_REF.y,SPECTRAL_REF.z);
 // Bounded relative measured BOA signal, not absolute calibrated albedo.
 return vec4(raw/max(reference,vec3(.00001)),value.a);
}
vec4 apron_macro(vec2 p,ivec2 owner){
 if(owner.y<=0||!grass_class(owner.x))return vec4(1.,1.,1.,0.);
 vec2 f=(p-APRON_MACRO_FIRST)/10.;ivec2 q=ivec2(floor(f));vec2 u=fract(f);
 vec4 v=mix(mix(apron_macro_sample(q,owner),apron_macro_sample(q+ivec2(1,0),owner),u.x),mix(apron_macro_sample(q+ivec2(0,1),owner),apron_macro_sample(q+ivec2(1),owner),u.x),u.y);
 if(v.a<=.00001)return vec4(1.,1.,1.,0.);
 vec3 sig=clamp(v.rgb/v.a*2.-1.,vec3(-1.),vec3(1.));
 vec3 raw=spectral_rgb(SPECTRAL_REF.x*exp2(sig.r),SPECTRAL_REF.y+sig.g*.16,SPECTRAL_REF.z+sig.b*.10);
 return vec4(raw/max(spectral_rgb(SPECTRAL_REF.x,SPECTRAL_REF.y,SPECTRAL_REF.z),vec3(.00001)),v.a);
}
vec3 n_decode(vec3 p,float angle){
 vec2 xy=transpose(rot(angle))*(p.xy*2.-1.);
 xy*=min(1.,.999/max(length(xy),.001));
 return vec3(xy,sqrt(max(.001,1.-dot(xy,xy))));
}
vec3 sample_c(sampler2D tex,vec2 uv,vec2 dx,vec2 dy,float foot){return textureGrad(tex,uv,dx*foot,dy*foot).rgb;}
vec2 sample_m(sampler2D tex,vec2 uv,vec2 dx,vec2 dy){return textureGrad(tex,uv,dx,dy).rg;}
void fragment(){
 vec2 p=world_p.xz;
 vec2 clamped=clamp(p,C_MIN,C_MAX);
 vec2 q=(clamped-C_MIN)/2.;
 ivec2 nearest=ivec2(floor(q+vec2(.5)));
 ivec2 cell=ivec2(min(floor(q),vec2(719.,479.)));
 vec2 f=q-vec2(cell);
 int source_class=int(round(c_post(nearest).r));
 vec4 support=c_cell(cell);
 bool inside=all(greaterThanEqual(p,C_MIN))&&all(lessThanEqual(p,C_MAX));
 int source_oid=int(round(support.a));
 int site_code=int(round(f.x+f.y<=1.?support.g:support.b));
 bool authored_pond=inside && site_code>0 && site_code<=2;
 float pond_level=site_code==1?c_pond_levels.x:c_pond_levels.y;
 // Shader wet bed only safely within exact physical native threshold.
 // Tiny floating-point boundary band remains the actual base material;
 // actual authored water surface mesh owns physical water visibility.
 bool wet=authored_pond && c_native_height(cell,f)<pond_level-.025-.00005;
 bool grass=grass_class(source_class) && !wet;
 bool source_eligible=inside && site_code==0 && grass && source_oid>0 && int(round(support.r))==source_class;
 vec3 grass_w=source_class==8?vec3(.35,.20,.45):(source_class==22?vec3(.15,.85,0.):(source_class==1?vec3(.85,.15,0.):vec3(.55,.45,0.)));
 if(source_eligible){
  vec3 fields=c_field_weights(p);
  float support_weight=clamp(dot(fields,vec3(1.)),0.,1.);
  vec3 field_type=fields/max(.001,support_weight);
  vec3 field_grass=field_type.x*vec3(.68,.32,0.)+field_type.y*vec3(.35,.20,.45)+field_type.z*vec3(.15,.85,0.);
  grass_w=mix(grass_w,field_grass,support_weight);
 }
 // Actual class16 channel ground is damp mineral substrate regardless of
 // whether independent authored stream water is active. It is not painted
 // water; actual canonical stream geometry alone supplies water surface.
 vec3 earth_w=(source_class==10)?vec3(0.,1.,0.):((wet || source_class==3 || source_class==14 || source_class==16 || source_class==17 || source_class==23)?vec3(0.,0.,1.):vec3(1.,0.,0.));
 // Outside actual source coverage, use a clearly non-classified exterior
 // slope fallback on real source apron geometry. No foreign spectral map.
 float outside_distance=length(p-clamped);
 float exterior_mix=smoothstep(0.,32.,outside_distance);
 float exterior_rock=smoothstep(.15,.58,1.-normalize(world_n).y);
 float grass_amount=mix(grass?1.:0.,1.-exterior_rock,exterior_mix);
 grass_w=mix(grass_w,vec3(.45,.55,0.),exterior_mix);
 earth_w=mix(earth_w,vec3(0.,1.,0.),exterior_mix);
 // Actual source classes own local exterior only, never the playable
 // ground. True field source uses source-relative signal, high-slope stone
 // retains metric roughness. Woody class is dark mineral substrate only,
 // not a claim that tree canopies or photographed foliage are rendered.
 ivec2 apron_owner=apron_nearest(p);
 float apron_weight=apron_edge_weight(p,outside_distance,apron_owner);
 int ac=apron_owner.x;
 vec3 apron_g=ac==8?vec3(.30,.25,.45):(ac==22?vec3(.15,.85,0.):(ac==1?vec3(.35,.65,0.):vec3(.25,.75,0.)));
 bool woody=ac==4||ac==5||ac==7||ac==11||ac==13||ac==18||ac==19||ac==20;
 bool moist=ac==3||ac==14||ac==16||ac==17||ac==23;
 bool exposed=ac==10||ac==6||ac==15;
 vec3 apron_e=woody?vec3(.16,0.,.84):(moist?vec3(0.,0.,1.):(exposed?vec3(.1,.9,0.):(ac==9?vec3(.2,.3,.5):vec3(1.,0.,0.))));
 bool mapped_grass=grass_class(ac);
 float local_grass=mapped_grass?1.:0.;
 // Mix premultiplied material group weights, not class numbers, to avoid
 // creating grass from an adjacent class/owner boundary.
 if(apron_weight>0.){
  vec3 a_g=mix(grass_w*grass_amount,apron_g*local_grass,apron_weight);
  vec3 a_e=mix(earth_w*(1.-grass_amount),apron_e*(1.-local_grass),apron_weight);
  grass_amount=dot(a_g,vec3(1.));
  grass_w=a_g/max(.00001,grass_amount);
  earth_w=a_e/max(.00001,1.-grass_amount);
 }

 float dist=length(VERTEX);float foot=1.+4.*smoothstep(25.,140.,dist);
 vec2 a=rot(.17)*p/1.35,b=rot(-.61)*p/1.4,c=rot(.51)*p/2.,d=rot(-.31)*p/1.,e=rot(.83)*p/2.,g=rot(-.25)*p/1.3;
 vec2 ax=dFdx(a),ay=dFdy(a),bx=dFdx(b),by=dFdy(b),cx=dFdx(c),cy=dFdy(c),dx=dFdx(d),dy=dFdy(d),ex=dFdx(e),ey=dFdy(e),gx=dFdx(g),gy=dFdy(g);
 vec3 color=vec3(0.);vec3 normal=vec3(0.);vec2 orm=vec2(0.);
 vec3 gw=grass_w*grass_amount,ew=earth_w*(1.-grass_amount);
 // Actual source group weights only; no grass material on protected
 // physical DIRT/WATER. All texture sampling retains original metrics.
 if(gw.x>.0001){
  color+=gw.x*sample_c(c_color_0,a,ax,ay,foot);
  normal+=gw.x*n_decode(sample_c(c_normal_0,a,ax,ay,1.),.17);
  orm+=gw.x*vec2(1.,sample_m(c_orm_0,a,ax,ay).r);
 }
 if(gw.y>.0001){
  color+=gw.y*sample_c(c_color_1,b,bx,by,foot);
  normal+=gw.y*n_decode(sample_c(c_normal_1,b,bx,by,1.),-.61);
  orm+=gw.y*sample_m(c_orm_1,b,bx,by);
 }
 if(gw.z>.0001){
  color+=gw.z*sample_c(c_color_2,c,cx,cy,foot);
  normal+=gw.z*n_decode(sample_c(c_normal_2,c,cx,cy,1.),.51);
  orm+=gw.z*sample_m(c_orm_2,c,cx,cy);
 }
 if(ew.x>.0001){
  color+=ew.x*sample_c(c_color_3,d,dx,dy,foot);
  normal+=ew.x*n_decode(sample_c(c_normal_3,d,dx,dy,1.),-.31);
  orm+=ew.x*sample_m(c_orm_3,d,dx,dy);
 }
 if(ew.y>.0001){
  color+=ew.y*sample_c(c_color_4,e,ex,ey,foot);
  normal+=ew.y*n_decode(sample_c(c_normal_4,e,ex,ey,1.),.83);
  orm+=ew.y*vec2(1.,sample_m(c_orm_4,e,ex,ey).r);
 }
 if(ew.z>.0001){
  color+=ew.z*sample_c(c_color_5,g,gx,gy,foot);
  normal+=ew.z*n_decode(sample_c(c_normal_5,g,gx,gy,1.),-.25);
  orm+=ew.z*sample_m(c_orm_5,g,gx,gy);
 }
 if(source_eligible){
  vec4 macro=c_macro(p,source_class,source_oid);
  vec2 edge=min(p-C_MIN,C_MAX-p);
  float boundary=smoothstep(0.,20.,min(edge.x,edge.y));
  // Existing measured metric microtexture stays; actual bounded relative
  // source signal grows in influence at field/horizon scale.
  color*=mix(vec3(1.),macro.rgb,macro.a*boundary*mix(.45,1.,smoothstep(8.,65.,dist)));
 }

 if(apron_weight>0.){
  ivec2 supported=apron_support(p);
  vec4 observed=apron_macro(p,supported);
  // Only actual same-owner grass spectral sample contributes. Class
  // boundaries, cloud or ambiguous source give neutral no colour signal.
  color*=mix(vec3(1.),observed.rgb,apron_weight*observed.a*mix(.45,1.,smoothstep(8.,65.,dist)));
 }
 // Optional authoritative coarse official WBM exterior. On the local
 // certified NLC apron, explicit land wins over coarse ocean overlap;
 // actual mapped mudflat retains damp mineral substrate (tide unknown).
 // Beyond NLC no class inferred. At ambiguous high sea/slope samples give
 // wet mineral rather than pretending a physically horizontal water plane.
 // This exact previous stock wide-ring land spectrum is not classified.
 // Inside the original apron, missing source remains original C PBR.
 // Collar blends into previous wide-ring neutral slope over 64m, then
 // exactly that source-less far land fallback owns all unclassified land.
 float ring_distance=length(p-clamp(p,APRON_LO,APRON_HI));
 float ring_mix=smoothstep(0.,64.,ring_distance);
 float ring_rock=smoothstep(.15,.55,1.-normalize(world_n).y);
 if(ring_mix>0.)color=mix(color,mix(vec3(.19,.24,.125),vec3(.26,.265,.24),ring_rock),ring_mix);
 float wb=0.;float quiet_water=0.;
 if(c_apron_wbm_active&&outside_distance>0.){
  int wk=int(round(texture(c_apron_water_classes,((p+8192.)/32.+.5)/513.).r*255.));
  float local_guard=apron_edge_weight(p,outside_distance,apron_owner);
  if(wk==1||wk==2){
   wb=(1.-local_guard)*smoothstep(0.,64.,outside_distance);
   float grade=1.-normalize(world_n).y;
   quiet_water=(1.-smoothstep(.030,.055,grade));
   if(wk==1)quiet_water*=1.-smoothstep(1.,2.,world_p.y);
  }
 }
 vec3 mineral=color*vec3(.54,.65,.68);
 vec3 water_tint=vec3(.035,.075,.09);
 if(wb>0.)color=mix(color,mix(mineral,water_tint,quiet_water),wb);
 ALBEDO=max(color,vec3(0.));
 float detail=1.-smoothstep(35.,130.,dist);
 NORMAL_MAP=normalize(normal+vec3(0.,0.,.00001))*.5+.5;
 NORMAL_MAP_DEPTH=.75*detail;
 AO=mix(1.,orm.r,.55*detail);
 ROUGHNESS=mix(clamp(orm.g,wet?.45:.60,.99),.88,1.-detail);
 SPECULAR=.22;
 if(ring_mix>0.){
  ROUGHNESS=mix(ROUGHNESS,.88,ring_mix);
  SPECULAR=mix(SPECULAR,.5,ring_mix);
  NORMAL_MAP_DEPTH*=1.-ring_mix;
  AO=mix(AO,1.,ring_mix);
 }
 if(wb>0.){
  ROUGHNESS=mix(ROUGHNESS,mix(.84,.14,quiet_water),wb);
  SPECULAR=mix(SPECULAR,mix(.22,.25,quiet_water),wb);
  NORMAL_MAP_DEPTH*=1.-wb*quiet_water;
 }
}
