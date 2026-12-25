// Volcanic surface art only. Uses the caller's exact unchanged hazard SDF.
// Aperiodic advected crust plates, damped far-field fissures and rare vents.
uniform bool caldera_lava_art=false;
uniform bool caldera_lava_refined=false;
uniform bool caldera_lava_ropy=false;
uniform bool caldera_lava_radiance=false;
float lava_hash(vec2 p){uint h=(uint(int(p.x)+65536)*73856093u)^(uint(int(p.y)+65536)*19349663u); h^=h>>13u;h*=1274126177u;return float(h&65535u)/65535.0;}
float lava_noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(lava_hash(i),lava_hash(i+vec2(1,0)),f.x),mix(lava_hash(i+vec2(0,1)),lava_hash(i+vec2(1,1)),f.x),f.y);}
// Flow orientation is visual kinematics: convection within existing pools,
// radial feeders downslope and opening crust along circular fissures. It is
// NOT an extra fluid body or velocity operation on the tire.
vec2 lava_direction(vec2 p){
 vec2 v=p-vec2(50.,0.); float r=max(length(v),.1); vec2 down=v/r;
 vec4 pools[5]=vec4[5](vec4(50,0,24,22),vec4(-680,350,33,43),vec4(500,-700,42,29),vec4(920,520,45,33),vec4(-1190,-620,38,27));
 for(int i=0;i<5;i++){vec2 off=p-pools[i].xy; if(length(off/pools[i].zw)<1.12){vec2 q=off/max(2.0,length(off));return normalize(vec2(-q.y,q.x)*.75+vec2(.31,.18));}}
 float a=atan(v.y,v.x);float ring=0.0;
 for(int i=0;i<3;i++){float ridge=340.0+510.0*float(i)+27.0*sin(a*3.0+float(i)*1.2)+12.0*sin(a*7.0+float(i)*.4);ring=max(ring,1.0-smoothstep(0.0,12.0,abs(r-ridge)));}
 return normalize(mix(down,vec2(-down.y,down.x),ring*.83)+vec2(.001,.002));
}
vec2 lava_advected(vec2 p,float t){
 vec2 d=lava_direction(p);float rate=.09+.19*lava_noise(p/31.0+vec2(8.7,19.1));
 return p-d*t*rate;
}
vec2 lava_plate(vec2 p){
 vec2 c=floor(p),f=fract(p);float a=100.,b=100.,id=0.;
 for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
  vec2 o=vec2(float(i),float(j)),k=c+o;
  vec2 q=o+vec2(.13)+vec2(lava_hash(k),lava_hash(k+vec2(97,37)))*.74-f;
  float d=dot(q,q);if(d<a){b=a;a=d;id=lava_hash(k+vec2(43,83));}else if(d<b){b=d;}
 }
 return vec2(sqrt(b)-sqrt(a),id);
}
// A separate continuous flowing-surface model: no polygons or Voronoi edges.
// Broad exposed tongues convect through dark layered pahoehoe. Longitudinal
// melt ribbons and transverse folded cooling fronts use directional coordinates
// local to a small advected region, with a continuous world-space warp.
float lava_thermal_core(vec2 p,float sdf){
 float core=max(0.0,-sdf);vec2 radial=p-vec2(50.,0.);float r=length(radial),a=atan(radial.y,radial.x);
 if(sdf<0.0){float fw[3]=float[3](2.6,2.4,3.1);for(int i=0;i<3;i++){float ridge=340.0+510.0*float(i)+27.0*sin(a*3.0+float(i)*1.2)+12.0*sin(a*7.0+float(i)*.4);if(cos(a*2.0+float(i)*1.6)>=.08){core=max(core,fw[i]-abs(r-ridge));}}}
 return core;
}
// Use stable metre coordinates for each actual hazard family. Projecting
// absolute world positions onto a rotating local frame creates an artificial
// singularity at the pool centre (found in the first native image).
float lava_wrap_angle(float a){return mod(a+3.14159265,6.2831853)-3.14159265;}
vec2 lava_flow_chart(vec2 p,vec2 q){
 vec4 pools[5]=vec4[5](vec4(50,0,24,22),vec4(-680,350,33,43),vec4(500,-700,42,29),vec4(920,520,45,33),vec4(-1190,-620,38,27));
 for(int i=0;i<5;i++){if(length((p-pools[i].xy)/pools[i].zw)<1.001){
  vec2 rel=q-pools[i].xy;float angle=.63+float(i)*.83;vec2 axis=vec2(cos(angle),sin(angle));
  return vec2(dot(rel,axis),dot(rel,vec2(-axis.y,axis.x)))+vec2(float(i)*33.8,float(i)*18.5);
 }}
 vec2 v=p-vec2(50.,0.),u=q-vec2(50.,0.);float r=length(v),a=atan(v.y,v.x),rr=length(u),aa=atan(u.y,u.x);
 float fw[3]=float[3](2.6,2.4,3.1);
 for(int i=0;i<3;i++){float base=340.+510.*float(i);float ridge=base+27.*sin(a*3.+float(i)*1.2)+12.*sin(a*7.+float(i)*.4);
  if(abs(r-ridge)<=fw[i]+.05&&cos(a*2.+float(i)*1.6)>=.079){
   // Put angular wrap in a closed arc, never across a molten ring.
   float origin=(3.14159265-float(i)*1.6)*.5;
   float qr=base+27.*sin(aa*3.+float(i)*1.2)+12.*sin(aa*7.+float(i)*.4);
   return vec2(base*lava_wrap_angle(aa-origin),rr-qr)+vec2(float(i)*54.,float(i)*19.);
 }}
 float feeders[3]=float[3](.68,2.25,-1.62);float best=10000.;int id=0;
 for(int i=0;i<3;i++){float angle=feeders[i]+.13*sin(r*.006+float(i)*1.7);float dist=abs(lava_wrap_angle(a-angle))*r;if(dist<best){best=dist;id=i;}}
 float qa=feeders[id]+.13*sin(rr*.006+float(id)*1.7);
 return vec2(rr,rr*lava_wrap_angle(aa-qa))+vec2(float(id)*37.,float(id)*21.);
}
vec4 lava_ropy_field(vec2 p,float sdf,float clock,float footprint){
 if(sdf>=0.0)return vec4(0.,0.,.5,0.);
 vec2 q=lava_advected(p,clock*1.65);
 // The scales are metres. World-space warp breaks repetition; smooth, elongated
 // noise produces broad liquid tongues rather than thin cell boundaries.
 vec2 drift=vec2(lava_noise(q/9.3+vec2(22.7,4.1)),lava_noise(q/11.2+vec2(83.,12.5)))-.5;
 vec2 w=q+drift*4.2;
 vec2 uv=lava_flow_chart(p,w);
 float broad=lava_noise(w/8.4+vec2(19.2,38.7));
 float ribbon=lava_noise(uv/vec2(6.7,1.35)+vec2(31.3,15.2));
 float lobes=lava_noise(w/2.1+vec2(52.4,9.3));
 float melt=broad*.40+ribbon*.48+lobes*.12;
 float core=smoothstep(.03,1.5,lava_thermal_core(p,sdf));
 float aa=clamp(footprint*.11,.018,.13);
 float exposed=smoothstep(.575-aa,.72+aa,melt)*core;
 // Narrow incandescent fronts are contiguous with larger melt tongues.
 float lip=smoothstep(.535,.60,melt)*(1.0-smoothstep(.60,.69,melt));
 float heat=clamp(.38+.55*melt+.20*exposed,0.,1.);
 // Uneven nested rope lobes. Rounded ridges bend sideways and overtake
 // neighbouring cooling fronts; no regular grid or angular plate edges.
 float fold_phase=uv.x*5.2+lava_noise(uv/vec2(2.6,.88)+vec2(78.,34.))*6.0+sin(uv.y*1.5+lobes*4.0)*2.1;
 float ridge=pow(.5+.5*cos(fold_phase),2.1);
 float fine=pow(.5+.5*cos(fold_phase*2.12+lobes*3.0),2.7);
 float relief=mix(.15+.73*ridge+.12*fine,.50+.14*lobes,exposed);
 relief=mix(relief,.52,smoothstep(.1,.65,footprint));
 float hot=clamp(exposed*.95+lip*.22*core,0.,1.);
 // Sparse rising bubbles remain inside the exposed liquid, not dry ground.
 vec2 cell=floor(q/.95);vec2 local=fract(q/.95)-vec2(.5);
 float age=fract(clock*.32+lava_hash(cell+vec2(7,81)));
 float bubble=sin(age*3.14159265)*(1.0-smoothstep(.015,.07,abs(length(local)-mix(.045,.15,age))))*smoothstep(.80,.98,lava_hash(cell+vec2(26,79)))*exposed;
 return vec4(clamp((hot+bubble*.16)*mix(1.,.84,smoothstep(.15,.80,footprint)),0.,1.),heat,relief,bubble);
}
// Approximate tangent-space centimetre relief derived from actual metre-scale
// fragment derivatives. This is shading only, no displaced/collision surface.
vec3 lava_ropy_normal(vec2 p,float relief,vec3 scan,float molten,float footprint){
 vec2 x=dFdx(p),y=dFdy(p);float det=x.x*y.y-x.y*y.x;
 vec2 grad=vec2(0.);
 if(abs(det)>0.000001){vec2 dh=vec2(dFdx(relief),dFdy(relief));grad=vec2(dh.x*y.y-dh.y*x.y,dh.y*x.x-dh.x*y.x)/det;}
 float fade=1.0-smoothstep(.08,.50,footprint);
 vec3 folded=normalize(vec3(clamp(-grad*.038,vec2(-.42),vec2(.42)),1.));
 return normalize(mix(scan,folded,fade*.48)*(1.0-molten*.77)+vec3(0.,0.,molten*.77));
}
// hot coverage, relative radiance temperature, folded crust modulation,
// localized bubble pulse. No hot emission outside the authored SDF mask.
vec4 lava_field(vec2 p,float sdf,float clock,float footprint){
 if(caldera_lava_ropy)return lava_ropy_field(p,sdf,clock,footprint);
 vec2 q=lava_advected(p,clock);vec2 direction=lava_direction(p);
 vec2 drift=vec2(lava_noise(q/3.7+vec2(7.1,18.3)),lava_noise(q/4.2+vec2(33.9,8.2)))-.5;
 vec2 warp=q+drift*2.35;
 if(caldera_lava_refined){
  // Sub-plate, aperiodic curved folds and cooled obstructions.
  warp+=(vec2(lava_noise(q/.78+vec2(51.3,4.2)),lava_noise(q/.93+vec2(9.2,81.4)))-.5)*.37;
 }
 float broad=lava_noise(warp/8.1+vec2(71.3,12.5))*.64+lava_noise(warp/2.5+vec2(29,33))*.36;
 float folded=lava_noise(vec2(dot(q,direction)*.34,dot(q,vec2(-direction.y,direction.x))*2.2)+drift*1.7);
 float heat=clamp(broad*.75+folded*.13+lava_noise(q/.68)*.12,0.,1.);
 // The width is an actual metre-scale feature. Antialias with a bounded
 // screen footprint and conserve apparent crack area rather than turning
 // distant subpixel fissures into a fully glowing sheet.
 vec2 plate=lava_plate(warp/1.26);float width=mix(.018,.074,heat)*mix(.72,1.17,plate.y);
 float aa=clamp(footprint/1.26*.65,.006,.42);
 float edge=(1.0-smoothstep(max(0.0,width-aa),width+aa,plate.x))*min(1.0,width/max(aa,.001));
 float rupture=smoothstep(.35,.68,heat+plate.y*.13);
 if(caldera_lava_refined){float sealed=lava_noise(warp/.46+vec2(43.6,17.4))*.74+lava_noise(warp/1.5+vec2(14.5,73.1))*.26;rupture*=mix(.12,1.0,smoothstep(.33,.69,sealed+heat*.10));}
 float opening=smoothstep(.72,.86,heat)*smoothstep(.28,.65,folded);
 // Ring SDF intentionally saturates at -0.04 inside an enabled arc.
 // Recover only its visual thermal core depth from known existing widths;
 // the actual hazard test and fragment emission mask remain authoritative.
 float core=max(0.0,-sdf);vec2 radial=p-vec2(50.,0.);float r=length(radial),a=atan(radial.y,radial.x);
 if(sdf<0.0){float fw[3]=float[3](2.6,2.4,3.1);for(int i=0;i<3;i++){float ridge=340.0+510.0*float(i)+27.0*sin(a*3.0+float(i)*1.2)+12.0*sin(a*7.0+float(i)*.4);float arc=cos(a*2.0+float(i)*1.6);if(arc>=.08){core=max(core,fw[i]-abs(r-ridge));}}}
 float interior=smoothstep(.12,2.2,core);
 vec2 cell=floor(q/.95);vec2 local=fract(q/.95)-vec2(.37+.26*lava_hash(cell+vec2(10,83)),.37+.26*lava_hash(cell+vec2(21,46)));
 float age=fract(clock*.21+lava_hash(cell+vec2(5,9)));
 float bubble=sin(age*3.14159265)*(1.0-smoothstep(.025,.065+min(.09,aa*.12),abs(length(local)-mix(.045,.17,age))))*smoothstep(.89,.99,lava_hash(cell+vec2(25,77)))*smoothstep(.53,.73,heat)*min(1.0,.035/max(aa,.001));
 float hot=clamp((edge*rupture*.90+opening*.88+bubble*.26)*mix(.30,1.0,interior),0.,1.);
 return vec4(hot,clamp(.27+.68*heat+.18*opening,0.,1.),clamp(.30+.43*plate.y+.27*folded,0.,1.),bubble);
}
// A bounded normalized radiance model shared by native and Web. Preserve
// the exact broad exposed melt coverage; introduce advected surface-skin
// dark streaks, warm internal convection and smaller glowing highlights.
// World-metre anisotropy follows stable hazard charts, never a camera UV.
vec3 lava_liquid_skin(vec2 p,float clock,float footprint,vec4 field){
 vec2 q=lava_advected(p,clock*1.65);
 vec2 uv=lava_flow_chart(p,q);
 float coarse=lava_noise(uv/vec2(1.7,.58)+vec2(16.1,72.4));
 float warp=(lava_noise(uv/vec2(2.8,.93)+vec2(41.8,13.3))-.5)*.49;
 float fine=lava_noise(vec2(uv.x/.64,(uv.y+warp)/.19)+vec2(29.3,9.7));
 // Fine thermal streaks vanish smoothly below a pixel, preserving mean.
 fine=mix(fine,.5,smoothstep(.07,.38,footprint));
 float skin=smoothstep(.21,.72,.56*coarse+.44*fine);
 float temp=clamp(field.y+(.5-coarse)*.19+(fine-.5)*.11,0.,1.);
 float intensity=clamp((.31+.28*temp)*mix(.53,1.08,skin),.0,.62);
 vec3 hue=mix(vec3(1.,.075,.008),vec3(1.,.38,.043),smoothstep(.42,.93,temp));
 return hue*intensity*field.x;
}
vec3 lava_surface_emission(vec2 p,float clock,float footprint,vec4 field,bool physical){
 if(caldera_lava_radiance)return lava_liquid_skin(p,clock,footprint,field)*(physical?1880.:1.);
 return vec3(0.);
}
vec3 lava_emission_color(float temperature){return mix(vec3(1.0,.058,.003),vec3(1.0,.34,.037),smoothstep(.43,.92,temperature));}
vec3 lava_crust_color(vec3 scan,vec4 field){
 if(caldera_lava_ropy){vec3 ropy=mix(scan*1.65,vec3(.039,.038,.036),.52)*mix(.77,1.30,field.z);return mix(ropy,caldera_lava_radiance?vec3(.105,.022,.004):vec3(.22,.043,.005),field.x*.9);}
 vec3 stone=mix(scan*1.75,vec3(.026,.023,.020),.42)*mix(.67,1.38,field.z);
 return mix(stone,vec3(.115,.033,.008),field.x*.76);
}

// Dry, nonemissive solidified margin: positive authoritative SDF only.
float lava_bank_weight(vec2 p,float sdf){
 if(sdf<0.0)return 0.0;
 float extent=.76+1.62*lava_noise(p/2.1+vec2(61.2,19.4));
 return 1.0-smoothstep(.025,extent,sdf);
}
