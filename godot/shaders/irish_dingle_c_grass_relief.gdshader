shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Exact C source data: floating native classes, native elevation, same
// polygon support, authored recipe IDs, actual field weights and source macro.
// No other location's landcover atlas or periodic earth mask.
uniform sampler2D c_source_atlas:filter_nearest,repeat_disable;
// Existing metric source displacement maps, linear data. The C DIRT path is
// separately opt-in and defaults off in this grass-specific shader.
uniform bool c_dirt_pbr_enabled=false;
uniform sampler2D c_height_0:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D c_height_1:repeat_enable,filter_linear_mipmap_anisotropic;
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
vec3 n_decode(vec3 p,float angle){
 vec2 xy=transpose(rot(angle))*(p.xy*2.-1.);
 xy*=min(1.,.999/max(length(xy),.001));
 return vec3(xy,sqrt(max(.001,1.-dot(xy,xy))));
}
vec3 sample_c(sampler2D tex,vec2 uv,vec2 dx,vec2 dy,float foot){return textureGrad(tex,uv,dx*foot,dy*foot).rgb;}
vec2 sample_m(sampler2D tex,vec2 uv,vec2 dx,vec2 dy){return textureGrad(tex,uv,dx,dy).rg;}
// Deterministic three-corner phase blend. Same metric UV scale, derivatives,
// inverse tangent normal rotations and PBR phase across every source map.
uint dirt_hash(uvec2 c){uint h=c.x*1597334677u^c.y*3812015801u;h=(h^(h>>16u))*2146121005u;h=(h^(h>>15u))*2221713035u;return h^(h>>16u);}
void dirt_phase_sample(sampler2D color_map,sampler2D normal_map,sampler2D orm_map,vec2 uv,vec2 dx,vec2 dy,float foot,float angle,bool rough_only,ivec2 cell,out vec3 color,out vec3 normal,out vec2 orm){
 uint h=dirt_hash(uvec2(cell));uint k=dirt_hash(uvec2(cell)+uvec2(71u,113u));
 float turn=float(h&3u)*1.57079632679;
 mat2 r=rot(turn);vec2 offset=vec2(float((h>>8u)&65535u),float((k>>8u)&65535u))/65536.;
 vec2 v=r*uv+offset;vec2 vx=r*dx,vy=r*dy;
 color=sample_c(color_map,v,vx,vy,foot);
 normal=n_decode(sample_c(normal_map,v,vx,vy,1.),angle+turn);
 vec2 m=sample_m(orm_map,v,vx,vy);orm=rough_only?vec2(1.,m.r):m;
}
void dirt_triplet(sampler2D color_map,sampler2D normal_map,sampler2D orm_map,vec2 uv,vec2 dx,vec2 dy,float foot,float angle,bool rough_only,vec2 p,float strength,out vec3 color,out vec3 normal,out vec2 orm){
 vec2 q=(p-C_MIN)/3.;ivec2 i=ivec2(floor(q));vec2 u=fract(q);
 ivec2 c0=i,c1=i+ivec2(1,0),c2=i+ivec2(0,1);vec3 w=vec3(1.-u.x-u.y,u.x,u.y);
 if(u.x+u.y>1.){c0=i+ivec2(1,1);c1=i+ivec2(0,1);c2=i+ivec2(1,0);w=vec3(u.x+u.y-1.,1.-u.x,1.-u.y);}
 w=w*w*(3.-2.*w);w/=max(.00001,dot(w,vec3(1.)));
 vec3 a,b,c,n0,n1,n2;vec2 o0,o1,o2;
 dirt_phase_sample(color_map,normal_map,orm_map,uv,dx,dy,foot,angle,rough_only,c0,a,n0,o0);
 dirt_phase_sample(color_map,normal_map,orm_map,uv,dx,dy,foot,angle,rough_only,c1,b,n1,o1);
 dirt_phase_sample(color_map,normal_map,orm_map,uv,dx,dy,foot,angle,rough_only,c2,c,n2,o2);
 vec2 m=sample_m(orm_map,uv,dx,dy);
 color=mix(sample_c(color_map,uv,dx,dy,foot),a*w.x+b*w.y+c*w.z,strength);
 normal=mix(n_decode(sample_c(normal_map,uv,dx,dy,1.),angle),n0*w.x+n1*w.y+n2*w.z,strength);
 orm=mix(rough_only?vec2(1.,m.r):m,o0*w.x+o1*w.y+o2*w.z,strength);
}
// True relative source displacement, not actual measured grass thickness.
// March along the real view ray into the source relief and interpolate
// the bracket. Every sample uses the ORIGINAL metric UV gradients.
vec2 c_grass_parallax(sampler2D height_source,vec2 uv,vec2 travel,vec2 dx,vec2 dy,float view_cos){
 int steps=int(mix(12.,6.,smoothstep(.25,.90,view_cos))+.5);
 float dt=1./float(steps);
 float prev_error=1.-textureGrad(height_source,uv,dx,dy).r;
 if(prev_error<=.0001)return uv;
 for(int i=1;i<=12;i++){
  if(i>steps)break;
  float depth=min(1.,float(i)*dt);vec2 q=uv+travel*depth;
  float error=1.-textureGrad(height_source,q,dx,dy).r-depth;
  if(error<=0.){
   // Bounded two-step bracket refinement prevents an unnecessarily
   // coarse depth crossing on high-frequency photographic source maps.
   float lo=depth-dt,hi=depth;float elo=prev_error,ehi=error;
   for(int j=0;j<2;j++){
    float mid=.5*(lo+hi);float em=1.-textureGrad(height_source,uv+travel*mid,dx,dy).r-mid;
    if(em>0.){lo=mid;elo=em;}else{hi=mid;ehi=em;}
   }
   float t=clamp(elo/max(.0001,elo-ehi),0.,1.);
   return uv+travel*mix(lo,hi,t);
  }
  prev_error=error;
 }
 return uv+travel;
}
vec2 c_grass_travel(vec3 along,float view_cos,float metric,float angle,float depth_m){
 vec2 slope=along.xz/max(.18,view_cos);
 slope*=min(1.,3./max(.001,length(slope)));
 return rot(angle)*(-slope*depth_m)/metric;
}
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
 // Only actual dry source DIRT, excluding every authored recipe triangle.
 vec2 dirt_edge=min(p-C_MIN,C_MAX-p);
 float dirt_fade=c_dirt_pbr_enabled && inside && !grass_class(source_class) && site_code==0?smoothstep(0.,16.,min(dirt_edge.x,dirt_edge.y)):0.;
 bool woody=source_class==5||source_class==7||source_class==11||source_class==13||source_class==18||source_class==19||source_class==20;
 int dirt_index=woody||source_class==16?5:(source_class==9||source_class==10?4:(source_class==21?3:-1));
 if(dirt_fade>0.){
  if(woody)earth_w=mix(earth_w,vec3(.12,.12,.76),dirt_fade);
  if(source_class==9)earth_w=mix(earth_w,vec3(.10,.65,.25),dirt_fade);
 }
 // Outside actual source coverage, use a clearly non-classified exterior
 // slope fallback on real source apron geometry. No foreign spectral map.
 float outside_distance=length(p-clamped);
 float exterior_mix=smoothstep(0.,32.,outside_distance);
 float exterior_rock=smoothstep(.15,.58,1.-normalize(world_n).y);
 float grass_amount=mix(grass?1.:0.,1.-exterior_rock,exterior_mix);
 grass_w=mix(grass_w,vec3(.45,.55,0.),exterior_mix);
 earth_w=mix(earth_w,vec3(0.,1.,0.),exterior_mix);
 float dist=length(VERTEX);float foot=1.+4.*smoothstep(25.,140.,dist);
 float dirt_phase=dirt_fade*(1.-smoothstep(90.,140.,dist));
 vec2 a=rot(.17)*p/1.35,b=rot(-.61)*p/1.4,c=rot(.51)*p/2.,d=rot(-.31)*p/1.,e=rot(.83)*p/2.,g=rot(-.25)*p/1.3;
 vec2 ax=dFdx(a),ay=dFdy(a),bx=dFdx(b),by=dFdy(b),cx=dFdx(c),cy=dFdy(c),dx=dFdx(d),dy=dFdy(d),ex=dFdx(e),ey=dFdy(e),gx=dFdx(g),gy=dFdy(g);
 // Exact source dry GRASS only: mapped wet grass22, any authored recipe,
 // physical DIRT, missing source polygon and outer fade remain unmodified.
 vec3 view_dir=normalize(CAMERA_POSITION_WORLD-world_p);
 vec3 actual_n=normalize(world_n);
 float view_cos=clamp(dot(view_dir,actual_n),0.,1.);
 vec3 along=view_dir-actual_n*view_cos;
 float grass_relief=source_eligible && source_class!=22 && !distant_backdrop?
  smoothstep(0.,16.,min(dirt_edge.x,dirt_edge.y))*(1.-smoothstep(6.,14.,dist))*smoothstep(.15,.28,view_cos)*(1.-smoothstep(.90,.995,view_cos)):0.;
 // Stock UVs remain exactly equal at zero contribution. No fake shadow,
 // extra color factor, modified source roughness or virtual geometry.
 vec2 relief_a=a,relief_b=b;
 if(grass_relief>0. && grass_w.x>.0001){
  vec2 travel=c_grass_travel(along,view_cos,1.35,.17,.018*grass_relief);
  relief_a=c_grass_parallax(c_height_0,a,travel,ax,ay,view_cos);
 }
 if(grass_relief>0. && grass_w.y>.0001){
  vec2 travel=c_grass_travel(along,view_cos,1.4,-.61,.028*grass_relief);
  relief_b=c_grass_parallax(c_height_1,b,travel,bx,by,view_cos);
 }
 vec3 color=vec3(0.);vec3 normal=vec3(0.);vec2 orm=vec2(0.);
 vec3 gw=grass_w*grass_amount,ew=earth_w*(1.-grass_amount);
 // Actual source group weights only; no grass material on protected
 // physical DIRT/WATER. All texture sampling retains original metrics.
 if(gw.x>.0001){
  color+=gw.x*sample_c(c_color_0,relief_a,ax,ay,foot);
  normal+=gw.x*n_decode(sample_c(c_normal_0,relief_a,ax,ay,1.),.17);
  orm+=gw.x*vec2(1.,sample_m(c_orm_0,relief_a,ax,ay).r);
 }
 if(gw.y>.0001){
  color+=gw.y*sample_c(c_color_1,relief_b,bx,by,foot);
  normal+=gw.y*n_decode(sample_c(c_normal_1,relief_b,bx,by,1.),-.61);
  orm+=gw.y*sample_m(c_orm_1,relief_b,bx,by);
 }
 if(gw.z>.0001){
  color+=gw.z*sample_c(c_color_2,c,cx,cy,foot);
  normal+=gw.z*n_decode(sample_c(c_normal_2,c,cx,cy,1.),.51);
  orm+=gw.z*sample_m(c_orm_2,c,cx,cy);
 }
 if(ew.x>.0001){
  if(dirt_index==3 && dirt_phase>0.){
   vec3 cc,nn;vec2 oo;
   dirt_triplet(c_color_3,c_normal_3,c_orm_3,d,dx,dy,foot,-.31,false,p,dirt_phase,cc,nn,oo);
   color+=ew.x*cc;normal+=ew.x*nn;orm+=ew.x*oo;
  }else{
  color+=ew.x*sample_c(c_color_3,d,dx,dy,foot);
  normal+=ew.x*n_decode(sample_c(c_normal_3,d,dx,dy,1.),-.31);
  orm+=ew.x*sample_m(c_orm_3,d,dx,dy);
  }
 }
 if(ew.y>.0001){
  if(dirt_index==4 && dirt_phase>0.){
   vec3 cc,nn;vec2 oo;
   dirt_triplet(c_color_4,c_normal_4,c_orm_4,e,ex,ey,foot,.83,true,p,dirt_phase,cc,nn,oo);
   color+=ew.y*cc;normal+=ew.y*nn;orm+=ew.y*oo;
  }else{
  color+=ew.y*sample_c(c_color_4,e,ex,ey,foot);
  normal+=ew.y*n_decode(sample_c(c_normal_4,e,ex,ey,1.),.83);
  orm+=ew.y*vec2(1.,sample_m(c_orm_4,e,ex,ey).r);
  }
 }
 if(ew.z>.0001){
  if(dirt_index==5 && dirt_phase>0.){
   vec3 cc,nn;vec2 oo;
   dirt_triplet(c_color_5,c_normal_5,c_orm_5,g,gx,gy,foot,-.25,false,p,dirt_phase,cc,nn,oo);
   color+=ew.z*cc;normal+=ew.z*nn;orm+=ew.z*oo;
  }else{
  color+=ew.z*sample_c(c_color_5,g,gx,gy,foot);
  normal+=ew.z*n_decode(sample_c(c_normal_5,g,gx,gy,1.),-.25);
  orm+=ew.z*sample_m(c_orm_5,g,gx,gy);
  }
 }
 if(source_eligible){
  vec4 macro=c_macro(p,source_class,source_oid);
  vec2 edge=min(p-C_MIN,C_MAX-p);
  float boundary=smoothstep(0.,20.,min(edge.x,edge.y));
  // Existing measured metric microtexture stays; actual bounded relative
  // source signal grows in influence at field/horizon scale.
  color*=mix(vec3(1.),macro.rgb,macro.a*boundary*mix(.45,1.,smoothstep(8.,65.,dist)));
 }
 ALBEDO=max(color,vec3(0.));
 float detail=1.-smoothstep(35.,130.,dist);
 NORMAL_MAP=normalize(normal+vec3(0.,0.,.00001))*.5+.5;
 NORMAL_MAP_DEPTH=.75*detail;
 AO=mix(1.,orm.r,.55*detail);
 float rough_floor=wet?.45:(source_class==16 && dirt_fade>0.?mix(.60,.24,dirt_fade):.60);
 ROUGHNESS=mix(clamp(orm.g,rough_floor,.99),.88,1.-detail);
 SPECULAR=.22;
}
