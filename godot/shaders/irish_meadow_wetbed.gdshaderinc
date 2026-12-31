// Ground-only source wetbed shading. The visual water-bearing tiles are
// exactly the physical 2m collision triangles (required independent LOD flag).
// This is therefore evaluated against actual triangle world_p.y, not a
// coastline tint, a coarse atlas or new geometry. All dry fragments are zero.
// Keep formulas aligned to IrishRollingMeadows and IrishRegionalTerrain.
// Source sediment: Poly Haven brown_mud_rocks_01, original CC0 1.3m PBR.
uniform vec4 wetbed_pond0=vec4(0.0,0.0,1.0,1.0);
uniform vec4 wetbed_pond1=vec4(0.0,0.0,1.0,1.0);
uniform vec4 wetbed_pond2=vec4(0.0,0.0,1.0,1.0);
uniform vec3 wetbed_levels=vec3(-999.0);
// Bound from the actual latched IrishRegionalTerrain physical profile.
uniform bool wetbed_natural_banks=false;
uniform bool wetbed_pool_riffle=false;
// Populated from exact active physical plan constants. Legacy tiers
// never read these arrays.
uniform bool wetbed_lower_active=false;
uniform vec4 wetbed_lower_reach_a[9];
uniform vec4 wetbed_lower_reach_b[9];
uniform vec3 wetbed_lower_pools[4];
uniform vec3 wetbed_lower_riffles[3];
uniform vec3 wetbed_lower_pockets[2];
uniform vec4 wetbed_lower_limits;
uniform vec4 wetbed_lower_bend_fall;
uniform vec4 wetbed_lower_width;
uniform vec4 wetbed_lower_side;
// Actual optional small tributary source. Disabled stock never reads arrays.
uniform bool wetbed_tributary_active=false;
uniform vec4 wetbed_tributary_reach[8];
uniform float wetbed_tributary_level_tangent[8];
uniform vec3 wetbed_tributary_bank[9];
uniform vec4 wetbed_tributary_limits;
uniform float wetbed_tributary_min_width;
uniform sampler2D wetbed_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wetbed_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wetbed_orm:repeat_enable,filter_linear_mipmap_anisotropic;
float pond_bed(vec3 p,vec4 q,float level){
 vec2 offset=p.xz-q.xy;
 if(any(greaterThan(abs(offset),q.zw*(wetbed_natural_banks?1.36:1.2))))return 0.0;
 vec2 rel=offset/q.zw;
 float angle=length(rel)>.00001?atan(rel.y,rel.x):0.0;
 float outline=1.0+.07*sin(angle*3.0+level*.041)+.04*cos(angle*5.0-.8);
 if(wetbed_natural_banks){
  float phase=level*.041+q.x*.013;
  outline=1.0+.18*exp(8.0*(cos(angle-phase)-1.0))-.16*exp(10.0*(cos(angle-phase-1.6)-1.0))+.11*exp(6.0*(cos(angle-phase-3.05)-1.0))+.025*sin(angle*5.0+.4);
 }
 float shore=length(rel)/outline;
 float depth=level-p.y;
 // Original physical site uses shore<1.02 and collision height<level-.025.
 // Exact same operation order as the canonical physical natural query.
 // Legacy old predicate retained; fixes actual dry cutoff float rounding.
 if(shore>=1.02 || (wetbed_natural_banks?!(p.y<level-.025):depth<=.025))return 0.0;
 return smoothstep(.025,.065,depth);
}
float wetbed_river_level(float x){
 float t=clamp((x+12.0)/912.0,0.0,1.0);
 return 9.0+135.0*(1.0-.82*t-.18*smoothstep(.03,.94,t))-2.3;
}
float wetbed_gaussian(float x,float mu,float spread){
 float q=(x-mu)/spread;
 return exp(-q*q);
}
// x0,x1,c0,c1 and c2..c5 from actual physical C² plan.
// Returns center, tangent and signed curvature of that source reach.
vec3 wetbed_lower_course(float x){
 vec4 a=wetbed_lower_reach_a[8];vec4 b=wetbed_lower_reach_b[8];
 for(int i=0;i<9;i++){
  if(x<=wetbed_lower_reach_a[i].y){a=wetbed_lower_reach_a[i];b=wetbed_lower_reach_b[i];break;}
 }
 float span=max(a.y-a.x,.001);float t=clamp((x-a.x)/span,0.,1.);
 float center=a.z+t*(a.w+t*(b.x+t*(b.y+t*(b.z+t*b.w))));
 float tangent=(a.w+t*(2.*b.x+t*(3.*b.y+t*(4.*b.z+t*5.*b.w))))/span;
 float second=(2.*b.x+t*(6.*b.y+t*(12.*b.z+t*20.*b.w)))/(span*span);
 return vec3(center,tangent,second/pow(1.+tangent*tangent,1.5));
}
float wetbed_lower_recipe_width(float x,float side,float fall,float legacy){
 vec3 course=wetbed_lower_course(x);
 float bend=smoothstep(wetbed_lower_bend_fall.x,wetbed_lower_bend_fall.y,abs(course.z));
 float arc_fall=fall/sqrt(1.+course.y*course.y);
 float fast=smoothstep(wetbed_lower_bend_fall.z,wetbed_lower_bend_fall.w,arc_fall);
 float pools=0.;float riffles=0.;
 for(int i=0;i<4;i++){vec3 q=wetbed_lower_pools[i];pools+=q.z*wetbed_gaussian(x,q.x,q.y);}
 for(int i=0;i<3;i++){vec3 q=wetbed_lower_riffles[i];riffles+=q.z*wetbed_gaussian(x,q.x,q.y);}
 float outer=-side*wetbed_lower_side.x*clamp(course.z/wetbed_lower_side.y,-1.,1.);
 vec3 p0=wetbed_lower_pockets[0];vec3 p1=wetbed_lower_pockets[1];
 float pocket=side*(p0.z*wetbed_gaussian(x,p0.x,p0.y)-p1.z*wetbed_gaussian(x,p1.x,p1.y));
 float lower=wetbed_lower_width.x+wetbed_lower_width.y*bend+wetbed_lower_width.z*(1.-fast)+pools-riffles-wetbed_lower_width.w*fast+outer+pocket;
 return mix(legacy,clamp(lower,wetbed_lower_side.z,wetbed_lower_side.w),smoothstep(wetbed_lower_limits.x,wetbed_lower_limits.y,x));
}
float wetbed_river_width(float x,float side){
 float base=3.8+.65*sin(x*.022)+.35*cos(x*.039);
 if(!wetbed_natural_banks)return base;
 if(wetbed_pool_riffle){
  // Exact source centerline curvature, longitudinal fall, and authored
  // asymmetric natural reach envelopes (IrishRollingMeadows.river_width).
  float tangent=22.0*.011*cos(x*.011+.7)+15.0*.024*cos(x*.024+.5);
  float second=-22.0*.011*.011*sin(x*.011+.7)-15.0*.024*.024*sin(x*.024+.5);
  float curvature=second/pow(1.0+tangent*tangent,1.5);
  float bend=smoothstep(.001,.009,abs(curvature));
  float fall=(wetbed_river_level(x-3.0)-wetbed_river_level(x+3.0))/6.0;
  float fast=smoothstep(.125,.165,fall);
  float reach_width=3.05+1.65*bend-.45*fast+.22*(1.0-fast);
  float pools=wetbed_gaussian(x,213.0,46.0)+1.25*wetbed_gaussian(x,516.0,73.0)+.85*wetbed_gaussian(x,704.0,37.0);
  float riffles=.40*wetbed_gaussian(x,350.0,31.0)+.55*wetbed_gaussian(x,620.0,37.0);
  float outer=-side*1.05*clamp(curvature/.009,-1.0,1.0);
  float pocket=side*.45*(wetbed_gaussian(x,190.0,45.0)-wetbed_gaussian(x,492.0,62.0)+wetbed_gaussian(x,730.0,43.0));
  float legacy=clamp(reach_width+pools-riffles+outer+pocket,2.25,6.6);
  if(wetbed_lower_active && x>wetbed_lower_limits.x)return wetbed_lower_recipe_width(x,side,fall,legacy);
  return legacy;
 }
 float pools=.64*sin(x*.015+1.2)+.36*cos(x*.027-.7);
 float flank=side*(.56*sin(x*.019+.5)+.22*cos(x*.039+1.2));
 return clamp(base+pools+flank,2.4,6.1);
}
// Mathematically identical cubic to IrishRollingMeadows.river_level,
// evaluated relative to a local 16m anchor. The source's double-derived
// high/low anchor residual avoids float32 cancellation at the strict .025m
// physical water depth boundary. No spatial/depth threshold expansion.
float wetbed_lower_precise_depth(float x,float y){
 float anchor=832.;
 vec4 c=vec4(14.9724140167236,2.26616467813301e-07,-0.124147740593894,0.000102454028697109);
 if(x<824.0){anchor=816.0;c=vec4(16.9846572875977,7.89477798690541e-07,-0.127360973178437,9.83730078368376e-05);}
 if(x<808.0){anchor=800.0;c=vec4(19.047269821167,-9.30343720284554e-07,-0.130443613095451,9.42919869765663e-05);}
 if(x<792.0){anchor=784.0;c=vec4(21.1581573486328,-1.46729735917006e-07,-0.133395660344937,9.02109661162951e-05);}
 if(x<776.0){anchor=768.0;c=vec4(23.3152332305908,2.97043634134297e-07,-0.136217114926894,8.61299452560239e-05);}
 if(x<760.0){anchor=752.0;c=vec4(25.5164089202881,-5.34951201558442e-07,-0.138907976841323,8.20489243957527e-05);}
 if(x<744.0){anchor=736.0;c=vec4(27.7595920562744,2.36055537783386e-07,-0.141468246088223,7.79679035354815e-05);}
 if(x<728.0){anchor=720.0;c=vec4(30.0426959991455,-2.33212336553379e-07,-0.143897922667594,7.38868826752103e-05);}
 if(x<712.0){anchor=704.0;c=vec4(32.3636283874512,9.36014970420729e-07,-0.146197006579436,6.98058618149391e-05);}
 if(x<696.0){anchor=688.0;c=vec4(34.7203025817871,9.00461202490987e-07,-0.14836549782375,6.57248409546679e-05);}
 if(x<680.0){anchor=672.0;c=vec4(37.1106300354004,-1.27580108966185e-06,-0.150403396400535,6.16438200943966e-05);}
 if(x<664.0){anchor=656.0;c=vec4(39.5325164794922,-8.06653567053672e-07,-0.152310702309791,5.75627992341254e-05);}
 if(x<648.0){anchor=640.0;c=vec4(41.9838752746582,-5.35372393528633e-07,-0.154087415551519,5.34817783738542e-05);}
 if(x<632.0){anchor=624.0;c=vec4(44.4626159667969,5.09463525588671e-07,-0.155733536125718,4.9400757513583e-05);}
 if(x<616.0){anchor=608.0;c=vec4(46.9666519165039,-5.15421959335072e-07,-0.157249064032388,4.53197366533118e-05);}
 if(x<600.0){anchor=592.0;c=vec4(49.4938888549805,1.17608954042225e-06,-0.15863399927153,4.12387157930406e-05);}
 if(x<584.0){anchor=576.0;c=vec4(52.0422439575195,-1.07397545434651e-06,-0.159888341843143,3.71576949327694e-05);}
 if(x<568.0){anchor=560.0;c=vec4(54.609619140625,1.33519874623289e-06,-0.161012091747227,3.30766740724982e-05);}
 if(x<552.0){anchor=544.0;c=vec4(57.1939315795898,1.74563867716415e-06,-0.162005248983783,2.89956532122269e-05);}
 if(x<536.0){anchor=528.0;c=vec4(59.7930908203125,1.12876547575524e-06,-0.162867813552809,2.49146323519557e-05);}
 if(x<520.0){anchor=512.0;c=vec4(62.4050064086914,4.56000194049011e-07,-0.163599785454308,2.08336114916845e-05);}
 if(x<504.0){anchor=496.0;c=vec4(65.027587890625,6.98764011985986e-07,-0.164201164688277,1.67525906314133e-05);}
 float d=x-anchor;
 return (c.x-y)+(c.y+d*(c.z+d*(c.w+d*8.50212679223169e-08)));
}
float brook_bed(vec3 p){
 float x=p.x;
 bool lower=wetbed_lower_active && x>wetbed_lower_limits.x;
 float end_start=lower?wetbed_lower_limits.z:792.0;
 float end_finish=lower?wetbed_lower_limits.w:808.0;
 if(x<=99.0 || x>=end_finish)return 0.0;
 float center=lower?wetbed_lower_course(x).x:67.0+22.0*sin(x*.011+.7)+15.0*sin(x*.024+.5);
 float width=wetbed_river_width(x,sign(p.z-center))*smoothstep(99.0,116.0,x)*(1.0-smoothstep(end_start,end_finish,x));
 if(width<.25)return 0.0;
 // Actual physical query is double precision while world vertex/GLSL
 // centers are float32. At the exact outside boundary, source center
 // roundoff of 4–8 micrometres admitted two physical dry pixels. Keep
 // a 50µm conservative visual margin only for natural banks; no scoring,
 // collisions or actual water shape changes. Strict real sampled wet
 // coverage must still be total, and the original legacy predicate exact.
 float offset=abs(p.z-center);
 if(wetbed_natural_banks?offset>=width-.00005:offset/width>=1.0)return 0.0;
 float level=wetbed_river_level(x);
 float depth=level-p.y;
 if(wetbed_natural_banks && !(p.y<level-.025)){
  // Only re-evaluate rare lower boundary points with the same physical
  // cutoff and stable source cubic; already positive outputs are exact.
  if(lower && abs(depth-.025)<.00003){
   float precise=wetbed_lower_precise_depth(x,p.y);
   if(precise>.025)return max(.0000001,smoothstep(.025,.065,precise));
  }
  return 0.0;
 }
 if(depth>.025)return smoothstep(.025,.065,depth);
 if(lower && abs(depth-.025)<.00003){
  float precise=wetbed_lower_precise_depth(x,p.y);
  if(precise>.025)return max(.0000001,smoothstep(.025,.065,precise));
 }
 return 0.0;
}
// Same monotonic Hermite operation order as IrishMeadowTributary.
float wetbed_tributary_hermite(float a,float b,float ma,float mb,float t,float dx){
 // Equivalent Hermite in a local relative basis, avoiding cancellation
 // of two large center coordinates. Strict half-width test unchanged.
 float delta=b-a;
 float m0=ma*dx,m1=mb*dx;
 return a+t*(m0+t*(3.*delta-2.*m0-m1+t*(m0+m1-2.*delta)));
}
vec2 wetbed_tributary_curve(float x){
 float q=clamp(x,wetbed_tributary_limits.x,wetbed_tributary_limits.y);
 for(int i=0;i<7;i++){
  vec4 a=wetbed_tributary_reach[i];vec4 b=wetbed_tributary_reach[i+1];
  if(q<=b.x){
   float span=b.x-a.x;float t=(q-a.x)/span;
   return vec2(wetbed_tributary_hermite(a.y,b.y,a.z,b.z,t,span),wetbed_tributary_hermite(a.w,b.w,wetbed_tributary_level_tangent[i],wetbed_tributary_level_tangent[i+1],t,span));
  }
 }
 return wetbed_tributary_reach[7].yw;
}
// Subtract the local Hermite anchor from the represented world point
// before evaluating its signed distance. Avoid rounding the absolute
// center and then subtracting it (the actual x645 near-edge miss).
float wetbed_tributary_signed_offset(float x,float z){
 float q=clamp(x,wetbed_tributary_limits.x,wetbed_tributary_limits.y);
 for(int i=0;i<7;i++){
  vec4 a=wetbed_tributary_reach[i];vec4 b=wetbed_tributary_reach[i+1];
  if(q<=b.x){
   float span=b.x-a.x,t=(q-a.x)/span;
   float delta=b.y-a.y,m0=a.z*span,m1=b.z*span;
   float relative=t*(m0+t*(3.*delta-2.*m0-m1+t*(m0+m1-2.*delta)));
   return (z-a.y)-relative;
  }
 }
 return z-wetbed_tributary_reach[7].y;
}
float wetbed_tributary_half_width(float x,float side){
 float q=clamp(x,wetbed_tributary_limits.x,wetbed_tributary_limits.y);
 float width=side<0.?wetbed_tributary_bank[8].y:wetbed_tributary_bank[8].z;
 for(int i=0;i<8;i++){
  vec3 a=wetbed_tributary_bank[i];vec3 b=wetbed_tributary_bank[i+1];
  if(q<=b.x){
   width=mix(side<0.?a.y:a.z,side<0.?b.y:b.z,smoothstep(a.x,b.x,q));break;
  }
 }
 return width*smoothstep(wetbed_tributary_limits.x,wetbed_tributary_limits.z,x);
}
float tributary_bed(vec3 p){
 if(!wetbed_tributary_active)return 0.;
 float x=p.x;
 if(x<wetbed_tributary_limits.x || x>wetbed_tributary_limits.y)return 0.;
 vec2 course=wetbed_tributary_curve(x);
 float signed_offset=wetbed_tributary_signed_offset(x,p.z);
 float offset=abs(signed_offset);
 float width=wetbed_tributary_half_width(x,sign(signed_offset));
 if(width<wetbed_tributary_min_width || offset/width>=1.)return 0.;
 // Same actual lower main-channel west edge, prior physical site priority.
 float main_width=wetbed_river_width(x,-1.)*smoothstep(99.,116.,x)*(1.-smoothstep(wetbed_lower_limits.z,wetbed_lower_limits.w,x));
 float main_edge=wetbed_lower_course(x).x-main_width;
 float level=x>=wetbed_tributary_limits.y?wetbed_river_level(wetbed_tributary_limits.y):mix(course.y,wetbed_river_level(x),smoothstep(wetbed_tributary_limits.w,wetbed_tributary_limits.y,x));
 if(!(p.y<level-.025))return 0.;
 // The exact source union is wet throughout the confluence seam if
 // both actual depths pass and the tributary's strict lateral test
 // already passed: west is tributary; east is main channel. Resolve
 // only float32 ambiguity at their shared edge, not any dry outer bank.
 if(p.z>main_edge && (p.z-main_edge>.00005 || wetbed_lower_precise_depth(x,p.y)<=.025))return 0.;
 return smoothstep(.025,.065,level-p.y);
}
float wetbed_weight(vec3 p){
 if(distant_backdrop)return 0.0;
 float original=max(max(pond_bed(p,wetbed_pond0,wetbed_levels.x),pond_bed(p,wetbed_pond1,wetbed_levels.y)),max(pond_bed(p,wetbed_pond2,wetbed_levels.z),brook_bed(p)));
 return wetbed_tributary_active?max(original,tributary_bed(p)):original;
}
vec2 wetbed_uv(vec3 p){return terrain_uv(p.xz,1.3,.37);}
vec3 wetbed_norm(vec3 tex){
 vec2 xy=transpose(cover_rotation(.37))*(tex.xy*2.0-1.0);
 xy*=min(1.0,.999/max(length(xy),.001));
 return vec3(xy,sqrt(max(.001,1.0-dot(xy,xy))));
}