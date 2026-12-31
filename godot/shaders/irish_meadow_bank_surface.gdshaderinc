// Independent dry shoreline art; never changes the strict wetbed mask.
uniform bool wetbank_surface_review=false;
uniform bool wetbank_eligibility_review=false;
uniform vec4 wetbank_eligibility_origins[5];
uniform vec4 wetbank_eligibility_sizes[5];
float wetbank_actual_eligibility(vec2 p){
 if(!wetbank_eligibility_review)return 1.;
 float eligible=0.;
 for(int k=0;k<5;k++){
  vec4 origin=wetbank_eligibility_origins[k],size=wetbank_eligibility_sizes[k];
  if(size.x<2. || size.y<2.)continue;
  float row=(p.x-origin.z)/size.z;
  if(row<0. || row>size.y-1.)continue;
  float center=0.;
  if(k==3)center=wetbed_lower_active && p.x>wetbed_lower_limits.x?wetbed_lower_course(p.x).x:67.+22.*sin(p.x*.011+.7)+15.*sin(p.x*.024+.5);
  if(k==4)center=wetbed_tributary_curve(p.x).x;
  float col=(p.y-origin.w-center)/size.w;
  if(col<0. || col>size.x-1.)continue;
  vec2 uv=(origin.xy+vec2(col,row)+.5)/irish_atlas_size;
  eligible=max(eligible,textureLod(landcover_weights,uv,0.).r);
 }
 return eligible;
}
// Actual dry shoreline transitions. Height and horizontal proximity to the
// physical water source both limit influence; no synthetic wet strip.
float wetbank_band(float signed_shore_m,float height_above){
 if(signed_shore_m>=1.55 || height_above>=.42)return 0.;
 return (1.-smoothstep(.10,1.55,max(signed_shore_m,0.)))*(1.-smoothstep(.025,.42,height_above));
}
float wetbank_pond(vec3 p,vec4 q,float level){
 vec2 offset=p.xz-q.xy;
 if(any(greaterThan(abs(offset),q.zw*1.36+vec2(1.55))))return 0.;
 vec2 rel=offset/q.zw;
 float angle=length(rel)>.00001?atan(rel.y,rel.x):0.;
 float phase=level*.041+q.x*.013;
 float outline=1.+.18*exp(8.*(cos(angle-phase)-1.))-.16*exp(10.*(cos(angle-phase-1.6)-1.))+.11*exp(6.*(cos(angle-phase-3.05)-1.))+.025*sin(angle*5.+.4);
 float shore=length(rel)/outline;
 return wetbank_band((shore-1.02)*min(q.z,q.w),p.y-level);
}
float wetbank_main(vec3 p){
 float x=p.x;
 bool lower=wetbed_lower_active && x>wetbed_lower_limits.x;
 float end_start=lower?wetbed_lower_limits.z:792.;
 float end_finish=lower?wetbed_lower_limits.w:808.;
 if(x<=99. || x>=end_finish)return 0.;
 float center=lower?wetbed_lower_course(x).x:67.+22.*sin(x*.011+.7)+15.*sin(x*.024+.5);
 float width=wetbed_river_width(x,sign(p.z-center))*smoothstep(99.,116.,x)*(1.-smoothstep(end_start,end_finish,x));
 if(width<.25)return 0.;
 return wetbank_band(abs(p.z-center)-width,p.y-wetbed_river_level(x));
}
float wetbank_tributary(vec3 p){
 if(!wetbed_tributary_active)return 0.;
 float x=p.x;
 if(x<wetbed_tributary_limits.x || x>wetbed_tributary_limits.y)return 0.;
 vec2 course=wetbed_tributary_curve(x);
 float width=wetbed_tributary_half_width(x,sign(p.z-course.x));
 if(width<wetbed_tributary_min_width)return 0.;
 float main_width=wetbed_river_width(x,-1.)*smoothstep(99.,116.,x)*(1.-smoothstep(wetbed_lower_limits.z,wetbed_lower_limits.w,x));
 float main_edge=wetbed_lower_course(x).x-main_width;
 float signed_shore=max(abs(p.z-course.x)-width,p.z-main_edge);
 float level=x>=wetbed_tributary_limits.y?wetbed_river_level(wetbed_tributary_limits.y):mix(course.y,wetbed_river_level(x),smoothstep(wetbed_tributary_limits.w,wetbed_tributary_limits.y,x));
 return wetbank_band(signed_shore,p.y-level);
}
float wetbank_hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float wetbank_noise(vec2 p){
 vec2 i=floor(p),f=fract(p);vec2 u=f*f*(3.-2.*f);
 return mix(mix(wetbank_hash(i),wetbank_hash(i+vec2(1.,0.)),u.x),mix(wetbank_hash(i+vec2(0.,1.)),wetbank_hash(i+vec2(1.)),u.x),u.y);
}
float wetbank_surface_weight(vec3 p,float wet,float distance_m){
 if(!wetbank_surface_review || !wetbed_natural_banks || distant_backdrop || wet>0.)return 0.;
 float field=max(max(wetbank_pond(p,wetbed_pond0,wetbed_levels.x),wetbank_pond(p,wetbed_pond1,wetbed_levels.y)),max(wetbank_pond(p,wetbed_pond2,wetbed_levels.z),max(wetbank_main(p),wetbank_tributary(p))));
 // Break the line with coherent world-metric variation. No dark painted
 // solid bank ring, no texture quality/physics change.
 float breakup=.48+.52*wetbank_noise(p.xz*1.35+vec2(17.,8.));
 return field*breakup*wetbank_actual_eligibility(p.xz)*(1.-smoothstep(65.,150.,distance_m));
}
vec3 wetbank_ground_color(vec3 original,vec4 source_weights,float damp,vec2 uv,vec2 dx,vec2 dy){
 if(damp<=0.)return original;
 vec3 turf=original*(1.-.19*damp); // wet pore darkening of real source turf
 float exposed=clamp(smoothstep(.08,.38,source_weights.z+source_weights.w),0.,1.);
 float sediment=damp*exposed*.32; // shallow damp exposed soil only
 return mix(turf,textureGrad(wetbed_color,uv,dx,dy).rgb*.88,sediment);
}
