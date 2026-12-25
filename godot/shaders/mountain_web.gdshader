shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// WebGL2 material: fifteen samplers (one optional native-only survey basin), still below the 16-unit fragment budget.
// Same height mesh, physical surface map and scanned PBR materials. Texture
// cost is deliberately lower than desktop's triplanar/29-map material.
uniform sampler2D cover_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cover_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cover_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D path_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D caldera_ash_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D caldera_ash_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D caldera_ash_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ice_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform int biome=0;
uniform int stage_index=0;
uniform float wind_clock=0.0;
uniform bool distant_backdrop=false;
uniform float snow_line=104.0;
uniform vec4 tarn_sites[4];
uniform vec4 tarn_levels;
varying vec3 world_p;
varying vec3 world_n;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){
 vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
// Localized 3x3 cellular crust; only evaluates within the lava channel.
float crust_edge(vec2 p){
 vec2 cell=floor(p),f=fract(p); float a=100.0,b=100.0;
 for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
  vec2 o=vec2(float(x),float(y)); vec2 q=o+vec2(hash(cell+o),hash(cell+o+vec2(23.1,7.9)))-f;
  float d=dot(q,q); if(d<a){b=a;a=d;}else if(d<b){b=d;}
 }
 return 1.0-smoothstep(.02,.17,sqrt(b)-sqrt(a));
}
uniform bool caldera_regional=false;
float caldera_signed_distance(vec2 p){
 float d=1000000.0;
 if(p.x>75.0&&p.x<1830.0){
  float feeder=140.0+85.0*sin(p.x*.0035+.65)+35.0*sin(p.x*.012);
  d=min(d,abs(p.y-feeder)-3.4);
 }
 d=min(d,max(abs(p.x-(335.0+.19*p.y+18.0*sin(p.y*.014)))-2.5,abs(p.y-35.0)-330.0));
 d=min(d,max(abs(p.x-(910.0-.24*p.y+18.0*sin(p.y*.014+1.3)))-2.1,abs(p.y+85.0)-390.0));
 d=min(d,max(abs(p.x-(1490.0+.15*p.y+18.0*sin(p.y*.014+2.6)))-2.8,abs(p.y-95.0)-355.0));
 d=min(d,(length((p-vec2(480.0,-230.0))/vec2(33.0,23.0))-1.0)*23.0);
 d=min(d,(length((p-vec2(820.0,180.0))/vec2(43.0,31.0))-1.0)*31.0);
 d=min(d,(length((p-vec2(1200.0,-70.0))/vec2(36.0,24.0))-1.0)*24.0);
 d=min(d,(length((p-vec2(1650.0,365.0))/vec2(48.0,29.0))-1.0)*29.0);
 return d;
}
uniform bool caldera_radial=false;
uniform bool kilauea_survey=false;
uniform bool kilauea_basalt=false;
uniform vec4 kilauea_authored_hazards[6];
uniform bool kilauea_basin_heat=false;
uniform sampler2D kilauea_basin_sdf : filter_nearest, repeat_disable;
uniform vec4 kilauea_basin_grid=vec4(0.0);
float kilauea_basin_distance(vec2 p){
    if(!kilauea_basin_heat){return 1000000.0;}
    vec2 uv=(p-kilauea_basin_grid.xy)/2.0;
    ivec2 size=ivec2(kilauea_basin_grid.zw);
    if(any(lessThan(uv,vec2(0.0)))||any(greaterThan(uv,vec2(size-ivec2(1))))){return 1000000.0;}
    ivec2 q=min(ivec2(floor(uv)),size-ivec2(2));
    vec2 f=uv-vec2(q);
    float a=texelFetch(kilauea_basin_sdf,q,0).r;
    float b=texelFetch(kilauea_basin_sdf,q+ivec2(1,0),0).r;
    float c=texelFetch(kilauea_basin_sdf,q+ivec2(0,1),0).r;
    float d=texelFetch(kilauea_basin_sdf,q+ivec2(1,1),0).r;
    return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}
float kilauea_lava_distance(vec2 p){
    float d=1000000.0;
    for(int i=0;i<6;i++){
        vec4 pool=kilauea_authored_hazards[i];
        vec2 q=(p-pool.xy)/max(pool.zw,vec2(.001));
        d=min(d,(length(q)-1.0)*min(pool.z,pool.w));
    }
    return min(d,kilauea_basin_distance(p));
}
float radial_delta(float a,float b){return atan(sin(a-b),cos(a-b));}
float radial_caldera_distance(vec2 p){
 vec2 v=p-vec2(50.0,0.0);float r=length(v),a=atan(v.y,v.x),d=1000000.0;
 float feeders[3]=float[3](.68,2.25,-1.62);float widths[3]=float[3](3.0,3.8,2.7);
 float fissures[3]=float[3](340.0,850.0,1370.0);float fw[3]=float[3](2.6,2.4,3.1);
 for(int i=0;i<3;i++){
  if(r>65.0&&r<1590.0){
   float angle=feeders[i]+.13*sin(r*.006+float(i)*1.7);
   float delta=radial_delta(a,angle);
   if(abs(delta)<1.57079633){d=min(d,abs(delta)*r-widths[i]);}
  }
  float ridge=fissures[i]+27.0*sin(a*3.0+float(i)*1.2)+12.0*sin(a*7.0+float(i)*.4);
  float arc=max(0.0,.08-cos(a*2.0+float(i)*1.6))*r;
  d=min(d,max(abs(r-ridge)-fw[i],arc-.04));
 }
 d=min(d,(length((p-vec2(50.0,0.0))/vec2(24.0,22.0))-1.0)*22.0);
 d=min(d,(length((p-vec2(-680.0,350.0))/vec2(33.0,43.0))-1.0)*33.0);
 d=min(d,(length((p-vec2(500.0,-700.0))/vec2(42.0,29.0))-1.0)*29.0);
 d=min(d,(length((p-vec2(920.0,520.0))/vec2(45.0,33.0))-1.0)*33.0);
 d=min(d,(length((p-vec2(-1190.0,-620.0))/vec2(38.0,27.0))-1.0)*27.0);
 return d;
}


// World-projected multiscale scan sampling for the radial volcanic terrain.
// Rotate the secondary samples to avoid lining up repeated strata on
// differently oriented walls. Near sampling remains the measured source
// width; the broad color-only field carries the distant geological mass.
vec2 caldera_rotated(vec2 xy){return mat2(vec2(.509,.861),vec2(-.861,.509))*xy+vec2(.31,.67);}
vec2 caldera_warp(vec2 xy){
 return xy+vec2(noise(xy*.17+vec2(4.5,19.1)),noise(xy*.21+vec2(39.2,9.7)))*.32;
}
vec3 caldera_cliff_color(vec3 pos,vec3 w,float dist){
 vec2 x=pos.zy/2.421,y=pos.xz/2.421,z=pos.xy/2.421;
 vec3 a=texture(rock_albedo,x).rgb*w.x+texture(rock_albedo,y).rgb*w.y+texture(rock_albedo,z).rgb*w.z;
 vec3 b=texture(rock_albedo,caldera_rotated(caldera_warp(x))).rgb*w.x+texture(rock_albedo,caldera_rotated(caldera_warp(y))).rgb*w.y+texture(rock_albedo,caldera_rotated(caldera_warp(z))).rgb*w.z;
 float blend=.25+.50*noise(pos.xz*.19+vec2(14.2,1.7));
 vec3 base=mix(a,b,blend);
 float far_mix=smoothstep(21.0,66.0,dist);
 if(far_mix>.01){
  vec3 broad=texture(rock_albedo,caldera_rotated(pos.zy/14.3)).rgb*w.x+texture(rock_albedo,caldera_rotated(pos.xz/14.3)).rgb*w.y+texture(rock_albedo,caldera_rotated(pos.xy/14.3)).rgb*w.z;
  base=mix(base,broad,far_mix*.78);
 }
 return base;
}
// Volcanic flow: darker insulating mobile crust, discontinuous hot cracks,
// locally open incandescent pools and rarer bubble crowns. World metres,
// anti-aliased fissures, radial downslope advection; actual hazard unchanged.
vec2 radial_molten(vec2 p,float clock){
 vec2 v=p-vec2(50.0,0.0);
 float r=length(v);
 vec2 outward=v/max(r,1.0);
 vec2 direction=mix(vec2(-outward.y,outward.x)*.46,outward,smoothstep(20.0,85.0,r));
 vec2 adv=p-direction*clock*.26;
 vec2 warp=vec2(noise(adv*.27),noise(adv*.33+vec2(31.7,8.4)));
 vec2 plates=(adv+warp*2.35)*vec2(.76,1.13);
 float edge=crust_edge(plates);
 float hot_field=noise(adv*.29+vec2(12.4,4.7))*.68+noise(adv*.81)*.32;
 float window=smoothstep(.33,.64,hot_field);
 float open=smoothstep(.69,.86,hot_field);
 float aa=clamp(length(fwidth(plates))*.32,0.0,.38);
 float vein=smoothstep(.66-aa,.94+aa,edge)*window;
 vec2 bc=floor(adv*.48),bf=fract(adv*.48)-.5;
 float age=fract(clock*.24+hash(bc));
 float ring=(1.0-smoothstep(.025,.073+aa,abs(length(bf)-mix(.045,.28,age))))*sin(age*3.14159)*smoothstep(.72,.93,hash(bc+vec2(5.8,2.1)));
 float fine=noise(adv*3.2);
 float hot=clamp(.015+vein*.72+open*.92+ring*.24,0.0,1.0);
 return vec2(hot,fine);
}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
uniform bool caldera_clip_enabled=false;
uniform vec4 caldera_contact_bounds=vec4(0.0);
uniform vec4 caldera_visual_extent=vec4(0.0);
#include "res://shaders/caldera_geology_material.gdshaderinc"
#include "res://shaders/caldera_lithofacies.gdshaderinc"
#include "res://shaders/caldera_lava_art.gdshaderinc"
#include "res://shaders/kilauea_basalt_material.gdshaderinc"
void fragment(){
    if(caldera_clip_enabled && caldera_radial) {
        vec2 q=world_p.xz;
        bool inside=all(greaterThanEqual(q,caldera_visual_extent.xy))&&all(lessThan(q,caldera_visual_extent.zw));
        bool contact=all(greaterThanEqual(q,caldera_contact_bounds.xy))&&all(lessThan(q,caldera_contact_bounds.zw));
        if(inside&&!contact&&radial_caldera_distance(q)>=24.0){discard;}
    }

 vec2 p=world_p.xz;
 float lava_pixel_footprint=caldera_lava_refined?max(length(dFdx(p)),length(dFdy(p))):0.0; vec3 n=normalize(world_n);
 float macro=noise(p*.045)*.68+noise(p*.13)*.32;
 float patch=noise(p*.31);
 float slope=1.0-abs(n.y);
 float rock=smoothstep(.13,.41,slope+.15*(patch-.5));
 if(stage_index==2){rock=max(rock,.68*smoothstep(.43,.88,macro+slope));}
 if(stage_index>=4){rock=max(rock,smoothstep(.18,.58,slope+.14*(patch-.5)));}
 float exposed=.5+.21*sin(p.x*.19+p.y*.28)+.15*sin(p.x*.43-p.y*.17)+.14*cos(p.x*.08+p.y*.14);
 float dirt=smoothstep(.55,.89,exposed+.12*(patch-.5))*(1.0-rock)*.55;
 if(stage_index==0){dirt*=.52;}
 if(biome!=0){dirt*=.50;}
 vec4 lith=vec4(0.0);
 vec3 survey_grade=vec3(1.0,0.0,0.0);
 if(kilauea_basalt){survey_grade=kilauea_basalt_weights(world_p,n);rock=survey_grade.y;dirt=survey_grade.z;}
 if(caldera_radial&&caldera_lithofacies){lith=lith_weights(world_p,n,radial_caldera_distance(p));rock=lith.y;dirt=lith.z;}
 else if(stage_index==3&&caldera_radial){
  // Scoria/loose angular talus forms irregular patches, not a sine corridor.
  vec3 geology=caldera_geology_weights(world_p,n,radial_caldera_distance(p));
  rock=geology.x;
  dirt=geology.y*.8;
 }
 float tile=(kilauea_basalt?2.421:(stage_index==3&&caldera_radial?1.5:(biome==0?1.7:2.4)))*(distant_backdrop&&!(caldera_radial&&caldera_lithofacies)?2.8:1.0);
 vec2 uv=p/tile; vec2 uv2=vec2(uv.x*.81-uv.y*.57,uv.x*.57+uv.y*.81)*.64+vec2(.31,.77);
 if(stage_index==3&&(caldera_radial||kilauea_basalt)){uv2=caldera_rotated(caldera_warp(uv));}
 vec3 a=mix(texture(cover_albedo,uv).rgb,texture(cover_albedo,uv2).rgb,stage_index==3&&(caldera_radial||kilauea_basalt)?.24+.55*patch:.36);
 vec3 an=texture(cover_normal,uv).rgb;
 float ar=texture(cover_rough,uv).r;
 if(stage_index==3&&(caldera_radial||kilauea_basalt)){
  float cover_blend=.24+.55*patch;
  vec3 second=texture(cover_normal,uv2).rgb*2.0-1.0;
  second.xy=transpose(mat2(vec2(.509,.861),vec2(-.861,.509)))*second.xy;
  an=normalize(mix(an*2.0-1.0,second,cover_blend))*.5+.5;
  ar=mix(ar,texture(cover_rough,uv2).r,cover_blend);
 }

 vec2 ruv=p/2.5;
 if(slope>.34){ruv=world_p.xy/2.5;}
 vec3 b=texture(rock_albedo,ruv).rgb;
 vec3 bn=texture(rock_normal,ruv).rgb;
 float br=texture(rock_rough,ruv).r;
 // Radial crater geometry has vertical walls in every orientation. The
 // former universal XY cliff projection smeared texture coordinates into
 // contour-shaped periodic bands. Use true world triplanar weights and
 // transform the combined world normal back to the actual mesh basis.
 if(stage_index==3&&(caldera_radial||kilauea_basalt)&&slope>.055){
  vec3 w=pow(abs(n),vec3(4.0));w/=max(w.x+w.y+w.z,.001);
  float cliff_scale=2.421;
  vec2 rx=world_p.zy/cliff_scale,ry=world_p.xz/cliff_scale,rz=world_p.xy/cliff_scale;
  vec3 tri_b=caldera_cliff_color(world_p,w,length(VERTEX));
  float tri_r=texture(rock_rough,rx).r*w.x+texture(rock_rough,ry).r*w.y+texture(rock_rough,rz).r*w.z;
  vec2 nx=texture(rock_normal,rx).xy*2.0-1.0,ny=texture(rock_normal,ry).xy*2.0-1.0,nz=texture(rock_normal,rz).xy*2.0-1.0;
  vec3 perturb=vec3(0,nx.y,nx.x)*w.x+vec3(ny.x,0,ny.y)*w.y+vec3(nz.x,nz.y,0)*w.z;
  perturb-=n*dot(perturb,n);
  vec3 tv=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*.6),0.0)).xyz);
  vec3 tri_n=normalize(vec3(dot(tv,TANGENT),dot(tv,BINORMAL),dot(tv,NORMAL)))*.5+.5;
  float blend_tri=smoothstep(.055,.20,slope);
  b=mix(b,tri_b,blend_tri);br=mix(br,tri_r,blend_tri);bn=mix(bn,tri_n,blend_tri);
 }

 vec2 path_uv=p/(kilauea_basalt?1.5:(stage_index==3&&caldera_radial?2.0:1.6));
 vec3 c=texture(path_albedo,path_uv).rgb;
 vec3 cn=texture(path_normal,path_uv).rgb;
 float cr=texture(path_rough,path_uv).r;
 if(kilauea_basalt){
  vec2 pv=caldera_rotated(caldera_warp(path_uv));
  c=mix(c,texture(path_albedo,pv).rgb,.45)*vec3(.43,.39,.36);
  vec3 ln=texture(path_normal,pv).rgb*2.0-1.0;
  ln.xy=transpose(mat2(vec2(.509,.861),vec2(-.861,.509)))*ln.xy;
  cn=normalize(mix(cn*2.0-1.0,ln,.45))*.5+.5;
  cr=mix(cr,texture(path_rough,pv).r,.45);
 }
 vec3 col=mix(mix(a,b,rock),c,dirt);
 vec3 nm=mix(mix(an,bn,rock),cn,dirt);
 float rough=mix(mix(ar,br,rock),cr,dirt);
 if(caldera_radial&&caldera_lithofacies){
  vec2 su=caldera_rotated(caldera_warp(p/2.0)),au=caldera_rotated(caldera_warp(p/3.0));
  vec3 sn=texture(path_normal,su).rgb*2.0-1.0,ash_n=texture(caldera_ash_normal,au).rgb*2.0-1.0;
  sn.xy=transpose(mat2(vec2(.509,.861),vec2(-.861,.509)))*sn.xy;ash_n.xy=transpose(mat2(vec2(.509,.861),vec2(-.861,.509)))*ash_n.xy;
  col=lith_albedo(a,b,texture(path_albedo,su).rgb,texture(caldera_ash_albedo,au).rgb,lith);
  nm=normalize((an*2.0-1.0)*lith.x+(bn*2.0-1.0)*lith.y+sn*lith.z+ash_n*lith.w)*.5+.5;
  rough=dot(lith,vec4(ar,br,texture(path_rough,su).r,texture(caldera_ash_rough,au).r));
 }else if(caldera_radial){
  float ash_weight=caldera_geology_weights(world_p,n,radial_caldera_distance(p)).z;
  if(ash_weight>.015){
   vec2 auv=caldera_rotated(p/3.0);
   vec3 ash_n=texture(caldera_ash_normal,auv).xyz*2.0-1.0;
   ash_n.xy=transpose(mat2(vec2(.509,.861),vec2(-.861,.509)))*ash_n.xy;
   col=mix(col,texture(caldera_ash_albedo,auv).rgb,ash_weight);
   nm=normalize(mix(nm*2.0-1.0,ash_n,ash_weight))*.5+.5;
   rough=mix(rough,texture(caldera_ash_rough,auv).r,ash_weight);
  }
 }
 if(stage_index<=1){col*=mix(vec3(.94,1.10,.79),vec3(1),max(rock,dirt));}
 if(stage_index==2){
  float meadow=smoothstep(.40,.76,patch)*(1.0-rock)*smoothstep(8.0,56.0,p.x)*.54;
  col=mix(col,texture(grass_albedo,p/1.9).rgb,meadow);
 }
 if(stage_index>=4){
  float ribbon=1.0-smoothstep(1.0,2.38,abs(p.y-.65*sin(p.x*.13))+.14*(patch-.5));
  float meadow=0.0;float wet=0.0;
  if(stage_index==4){
   meadow=smoothstep(snow_line-6.0,snow_line+9.0,p.x)*(1.0-rock);
   for(int i=0;i<4;i++){
    vec4 site=tarn_sites[i];vec2 rel=(p-site.xy)/site.zw;
    float ang=atan(rel.y,rel.x);
    float d=length(rel)/(1.0+.07*sin(ang*3.0+tarn_levels[i]*.041)+.04*cos(ang*5.0-.8));
    wet=max(wet,(1.0-smoothstep(.91,1.22,d))*(1.0-smoothstep(.08,.80,world_p.y-tarn_levels[i])));
   }
  }
  ribbon*=1.0-max(meadow,wet);
  if(distant_backdrop){ribbon=0.0;}
  vec3 ice=texture(ice_albedo,p/2.45).rgb;
  float il=dot(ice,vec3(.2126,.7152,.0722));
  ice=mix(ice,il*vec3(.72,.94,1.16),.6);
  col=mix(col,ice,ribbon*.75);
  col=mix(col,texture(grass_albedo,p/1.75).rgb,meadow*(1.0-wet));
  col=mix(col,b*vec3(.64,.73,.77),wet);
  rough=mix(rough,.26,ribbon*.75);
  if(stage_index==4){
   float powder=(1.0-rock)*(1.0-max(meadow,wet))*(1.0-ribbon);
   float windfield=noise(p*vec2(.011,.026)+vec2(17.4,8.1));
   float crust=smoothstep(.33,.79,noise(p*vec2(.062,.21)+vec2(windfield*3.0,2.4))*.64+windfield*.36);
   col*=mix(vec3(1.0),mix(vec3(.79,.88,.99),vec3(1.05,1.04,1.01),crust),powder);
   vec2 grains=p*vec2(5.5,8.0)+vec2(crust*2.3,windfield*1.6);
   float micro=noise(grains);
   vec2 grain_grad=vec2(noise(grains+vec2(.31,0.0))-micro,noise(grains+vec2(0.0,.31))-micro);
   nm.xy+=grain_grad*.09*powder*(distant_backdrop?0.0:1.0)*(1.0-smoothstep(10.0,40.0,length(VERTEX)));
   rough=mix(rough,mix(.68,.96,crust),powder*.68);
  }
 }
 if(stage_index==3&&caldera_radial){
  vec3 geology=caldera_geology_weights(world_p,n,radial_caldera_distance(p));
  if(!caldera_lithofacies){col=caldera_geology_grade(col,geology);rough=mix(rough,mix(.78,.97,geology.z),.38);}
  else{rough=mix(rough,.92,lith.w*.20);}
 }
 if(kilauea_basalt){col=kilauea_basalt_grade(col,survey_grade);rough=clamp(rough,.67,.98);}
 if(stage_index==3&&!distant_backdrop){
  float lava=caldera_regional?(1.0-smoothstep(-.40,.38,kilauea_survey?kilauea_lava_distance(p):(caldera_radial?radial_caldera_distance(p):caldera_signed_distance(p)))):(1.0-smoothstep(1.13,1.68,abs(p.y-8.0-2.0*sin(p.x*.14))));
  if(caldera_radial&&caldera_lava_art&&caldera_lava_refined){
   float bank=lava_bank_weight(p,radial_caldera_distance(p));
   if(bank>.001){vec2 ub=p/2.421;vec3 dry=texture(rock_albedo,ub).rgb;col=mix(col,lava_crust_color(dry,vec4(0.,0.,.55,0.)),bank*.88);rough=mix(rough,.91,bank*.72);nm=mix(nm,texture(rock_normal,ub).rgb,bank*.60);}
  }
  if(lava>.005&&kilauea_survey&&kilauea_basin_heat&&kilauea_basin_distance(p)<.38){
   float bed=1.0-smoothstep(-.40,.38,kilauea_basin_distance(p));
   vec2 dir=normalize(n.xz+vec2(.0001,.0002));
   vec2 q=p-dir*wind_clock*.18;
   float broad_heat=noise(q*.027+vec2(11.9,37.1));
   float fissure=noise(q*vec2(.23,.41)+vec2(noise(q*.07)*1.8,broad_heat*2.7));
   float liquid=smoothstep(.57,.84,broad_heat)*smoothstep(.42,.76,fissure);
   col=mix(col,mix(vec3(.018,.014,.011),vec3(.29,.048,.009),liquid),bed*.87);
   EMISSION=vec3(1.25,.18,.012)*bed*liquid;
   rough=mix(rough,mix(.92,.44,liquid),bed);
  }else if(lava>.005&&caldera_radial&&caldera_lava_art){
   lava=1.0-smoothstep(-.025,caldera_lava_refined?0.0:.035,radial_caldera_distance(p));
   float footprint=caldera_lava_refined?lava_pixel_footprint:max(length(dFdx(p)),length(dFdy(p)));
   vec4 field=lava_field(p,radial_caldera_distance(p),wind_clock,footprint);
   vec2 uv_lava=lava_advected(p,wind_clock)/2.421,rot_lava=caldera_rotated(caldera_warp(uv_lava));
   vec3 scan=mix(texture(rock_albedo,uv_lava).rgb,texture(rock_albedo,rot_lava).rgb,.45);
   vec3 ln_a=texture(rock_normal,uv_lava).xyz*2.0-1.0,ln_b=texture(rock_normal,rot_lava).xyz*2.0-1.0;
   if(caldera_lava_refined){ln_b.xy=transpose(mat2(vec2(.509,.861),vec2(-.861,.509)))*ln_b.xy;}
   vec3 lava_n=normalize(mix(ln_a,ln_b,.45));
            if(caldera_lava_ropy){lava_n=lava_ropy_normal(p,field.z,lava_n,field.x,footprint);}
   col=mix(col,lava_crust_color(scan,field),lava);
   EMISSION=lava*(caldera_lava_radiance?lava_surface_emission(p,wind_clock,footprint,field,false):lava_emission_color(field.y)*field.x*(caldera_lava_ropy?(.26+1.10*field.y):(.38+1.24*field.y)));
   rough=mix(rough,mix(clamp(texture(rock_rough,uv_lava).r*.20+.73,.80,.96),caldera_lava_ropy?.30:.48,field.x),lava);
   nm=mix(nm,lava_n*.5+.5,lava*(1.0-field.x*.88)*(1.0-smoothstep(.07,.34,footprint)));
  }else if(lava>.005 && caldera_radial){
   vec2 melt=radial_molten(p,wind_clock);
   vec3 crust=mix(vec3(.026,.023,.021),vec3(.081,.051,.035),melt.y);
   col=mix(col,mix(crust,vec3(.42,.077,.009),melt.x),lava);
   EMISSION=vec3(2.2,.30,.013)*lava*pow(melt.x,1.25);
   rough=mix(rough,mix(.92,.34,melt.x),lava);
  }else if(lava>.005){
   vec2 advected=vec2(p.x-wind_clock*.56,p.y);
   vec2 crust_uv=(advected+vec2(noise(advected*.58),noise(advected*.71+vec2(22.0,8.0)))*.57)*vec2(1.37,1.92);
   float veins=crust_edge(crust_uv);
   vec2 bc=floor(advected*vec2(.78,1.12)),bf=fract(advected*vec2(.78,1.12))-.5;
   float age=fract(wind_clock*.41+hash(bc));
   float bubble=(1.0-smoothstep(.035,.12,abs(length(bf)-mix(.045,.31,age))))*sin(age*3.14159);
   veins=clamp(veins+bubble*.58,0.0,1.0);
   float fine=noise(advected*5.7);
   vec3 crust=mix(vec3(.023,.016,.013),vec3(.105,.041,.016),fine);
   col=mix(col,mix(crust,vec3(.62,.10,.009),veins),lava);
   EMISSION=vec3(1.7,.35,.025)*lava*(.07+.93*veins)*(.71+.29*fine);
   rough=mix(rough,.29+.57*(1.0-veins),lava);
  }
 }
 // Compatibility has no photometric exposure shoulder; retain alpine
 // snow/highlight detail rather than clipping the sun-facing white facets.
 if(stage_index==4){col*=.74;}
 ALBEDO=col*mix(.87,1.11,macro);
 NORMAL_MAP=nm; NORMAL_MAP_DEPTH=distant_backdrop?.32:.83;
 if(stage_index==3&&(caldera_radial||kilauea_basalt)){
  NORMAL_MAP_DEPTH*=mix(.22,1.0,1.0-smoothstep(16.0,58.0,length(VERTEX)));
 }
 ROUGHNESS=clamp(rough,.28,1.0); SPECULAR=kilauea_basalt?.21:.34;
}
