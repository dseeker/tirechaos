// Volcanic surface art only. Uses the caller's exact unchanged hazard SDF.
// Aperiodic advected crust plates, damped far-field fissures and rare vents.
uniform bool caldera_lava_art=false;
uniform bool caldera_lava_refined=false;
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
// hot coverage, relative radiance temperature, folded crust modulation,
// localized bubble pulse. No hot emission outside the authored SDF mask.
vec4 lava_field(vec2 p,float sdf,float clock,float footprint){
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
vec3 lava_emission_color(float temperature){return mix(vec3(1.0,.058,.003),vec3(1.0,.34,.037),smoothstep(.43,.92,temperature));}
vec3 lava_crust_color(vec3 scan,vec4 field){
 vec3 stone=mix(scan*1.75,vec3(.026,.023,.020),.42)*mix(.67,1.38,field.z);
 return mix(stone,vec3(.115,.033,.008),field.x*.76);
}

// Dry, nonemissive solidified margin: positive authoritative SDF only.
float lava_bank_weight(vec2 p,float sdf){
 if(sdf<0.0)return 0.0;
 float extent=.76+1.62*lava_noise(p/2.1+vec2(61.2,19.4));
 return 1.0-smoothstep(.025,extent,sdf);
}
