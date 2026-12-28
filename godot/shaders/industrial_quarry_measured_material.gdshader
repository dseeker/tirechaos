shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D gravel_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float concrete_scale_m=4.5;
uniform float gravel_scale_m=1.5;
uniform bool reference_weathering=false;

// Optional source-only native exterior palette. Original yard shader logic
// is retained exactly where the hard source mask is not qualified.
uniform sampler2D measured_rock_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D measured_rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D measured_rock_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D measured_grass_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D measured_grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D measured_grass_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D measured_cliff_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D measured_cliff_surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D measured_rules : filter_linear_mipmap, repeat_disable;
uniform sampler2D measured_chroma : filter_linear_mipmap, repeat_disable;
varying vec3 world_pos;
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),f.x),f.y);}

vec3 projection_weights(vec3 gn){vec3 w=pow(abs(gn),vec3(4.0));return w/max(w.x+w.y+w.z,0.00001);}
vec3 axis_signs(vec3 gn){return mix(vec3(-1.0),vec3(1.0),step(vec3(0.0),gn));}
vec4 phase_sample(sampler2D tex,vec2 uv,float phase){return mix(texture(tex,uv),texture(tex,uv+vec2(.367,.713)),phase);}
vec4 quarry_tri(sampler2D tex,vec3 p,vec3 gn,float metres,float phase){
 vec3 sg=axis_signs(gn);vec3 w=projection_weights(gn);
 vec2 u=vec2(-sg.x*p.z,p.y)/metres;vec2 v=vec2(p.x,-sg.y*p.z)/metres;vec2 z=vec2(sg.z*p.x,p.y)/metres;
 return phase_sample(tex,u,phase)*w.x+phase_sample(tex,v,phase)*w.y+phase_sample(tex,z,phase)*w.z;
}
// NormalGL XY vectors projected into the actual world-axis tangent bases.
// A flat texture returns zero perturbation for any geometric orientation.
vec3 quarry_delta(sampler2D tex,vec3 p,vec3 gn,float metres,float phase){
 vec3 sg=axis_signs(gn);vec3 w=projection_weights(gn);
 vec2 u=vec2(-sg.x*p.z,p.y)/metres;vec2 v=vec2(p.x,-sg.y*p.z)/metres;vec2 z=vec2(sg.z*p.x,p.y)/metres;
 vec2 a=phase_sample(tex,u,phase).rg*2.0-1.0;vec2 b=phase_sample(tex,v,phase).rg*2.0-1.0;vec2 c=phase_sample(tex,z,phase).rg*2.0-1.0;
 vec3 d=vec3(0.0,a.y,-sg.x*a.x)*w.x+vec3(b.x,0.0,-sg.y*b.y)*w.y+vec3(sg.z*c.x,c.y,0.0)*w.z;
 return d-gn*dot(d,gn);
}
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;}
void fragment(){
 vec2 p=world_pos.xz;
 float broad=noise2(p*.045), mottled=noise2(p*.30);
 float blend=smoothstep(.22,.82,noise2(p*.14));
 // Photographic cracks, pores, aggregate and stains, in actual metres.
 // Two phase-shifted samples vary the long yard without stretching the scan.
 vec2 uv=p/concrete_scale_m;
 vec2 uv2=uv+vec2(.367,.713);
 vec3 col=mix(texture(concrete_color,uv).rgb,texture(concrete_color,uv2).rgb,blend*.68);
 vec3 arm=mix(texture(concrete_arm,uv).rgb,texture(concrete_arm,uv2).rgb,blend*.68);
 vec3 cn=mix(texture(concrete_normal,uv).rgb,texture(concrete_normal,uv2).rgb,blend*.68);
 float asphalt=smoothstep(50.,62.,p.x)*(1.0-smoothstep(93.,105.,p.x));
 float crushed=smoothstep(128.,143.,p.x)*(1.0-smoothstep(221.,236.,p.x));
 float exterior=max(smoothstep(38.,45.,abs(p.y)),max(1.0-smoothstep(-27.,-20.,p.x),smoothstep(320.,328.,p.x)));
 crushed=max(crushed,exterior);
 vec2 gv=p/gravel_scale_m;
 vec3 gravel=texture(gravel_color,gv).rgb;
 vec3 gn=texture(gravel_normal,gv).rgb;
 float gr=texture(gravel_rough,gv).r;
 // Concrete control joints, narrow millimetre-scale gaps with dirt buildup.
 float joint_distance=min(abs(fract(p.x/6.+.5)-.5)*6.,abs(fract(p.y/4.+.5)-.5)*4.);
 // Photo-led pilot: offset alternate slab rows, never a repeated laser-line
 // grid. Wider weathered seams at loaded yard edges and aggregate exposed
 // beside repairs. This is purely material shading, no collision changes.
 if(reference_weathering){
  float row=floor(p.y/4.+.5);
  float stagger=mod(row,2.0)*3.0;
  float drift=(noise2(vec2(p.y*.38,row*.71))-.5)*.045;
  float jx=abs(fract((p.x+stagger+drift)/6.+.5)-.5)*6.;
  float jy=abs(fract((p.y+.025*noise2(p*.7))/4.+.5)-.5)*4.;
  joint_distance=min(jx,jy);
 }
 float aa=max(.008,length(fwidth(p))*.70);
 float seam=(1.0-smoothstep(.006,.026+aa,joint_distance))*min(1.0,.026/max(aa,.026))*(1.0-asphalt)*(1.0-crushed);
 float grime=(1.0-smoothstep(.022,.11+aa,joint_distance))*min(1.0,.08/max(aa,.08))*(1.0-asphalt)*(1.0-crushed);
 float shoulder=smoothstep(12.,31.,abs(p.y));
 float wet=smoothstep(.67,.87,noise2(p*.10)+.11*noise2(p*.36));
 // Separate surface conditions, not fake terrain height or route barriers.
 col*=mix(.78,1.08,broad)*mix(.91,1.04,mottled);
 col=mix(col,col*vec3(.48,.49,.50),asphalt*.78);
 col=mix(col,gravel*.69,crushed*.94);
 col=mix(col,gravel*vec3(.32,.33,.31)*mix(.83,1.08,broad),exterior*.80);
 col=mix(col,col*vec3(.62,.54,.42),shoulder*.28);
 col*=1.0-seam*.35-grime*.09;
 col=mix(col,col*.62,wet*.44);
 float ref_roughness=0.;float ref_ao=0.;float ref_normal_scale=1.;
 if(reference_weathering){
  // Irregular oil/water stains concentrate around actual working pads,
  // not a constant centerline. Broken soft-edged tyre rub strips vary
  // slowly along the yard and disappear across gravel/depot transitions.
  float workshop=smoothstep(3.,17.,p.x)*(1.-smoothstep(100.,128.,p.x));
  workshop=max(workshop,smoothstep(226.,251.,p.x)*(1.-smoothstep(306.,318.,p.x)));
  float puddle=smoothstep(.70,.86,noise2(p*.071+vec2(4.,8.))+.18*noise2(p*.27));
  float oil=puddle*workshop*(.30+.55*smoothstep(4.,24.,abs(p.y)))*(1.-crushed);
  float repair=smoothstep(.78,.89,noise2(p*.064+vec2(17.,3.))+.12*noise2(p*.7))*(1.-crushed);
  float chipped=(1.-smoothstep(.025,.16+aa,joint_distance))*smoothstep(.53,.78,noise2(p*.94)+.16*noise2(p*3.1))*(1.-crushed)*(1.-asphalt);
  chipped*=min(1.,.11/max(aa,.11));
  float rub_width=.55+.65*noise2(vec2(p.x*.081,9.));
  float offset=2.3+.7*noise2(vec2(p.x*.061,8.));
  float rub=(1.-smoothstep(.10,rub_width,abs(abs(p.y)-offset)))*smoothstep(.36,.72,noise2(p*.093+vec2(9.,6.)))*(1.-crushed);
  col=mix(col,gravel*.72,chipped*.46);
  col=mix(col,col*vec3(.62,.67,.67),oil*.64);
  col=mix(col,col*vec3(.72,.74,.72),rub*.40);
  col=mix(col,col*vec3(.80,.83,.80),repair*.34);
  // Concrete slab-age variation in low contrast. Preserve photographed
  // macro texture, weathering tint and correct linear PBR channels.
  float slab_id=hash2(vec2(floor((p.x+mod(floor(p.y/4.+.5),2.)*3.)/6.+.5),floor(p.y/4.+.5)));
  col*=mix(.91,1.05,slab_id*(1.-crushed)+.5*crushed);
  ref_roughness=-oil*.22+repair*.04+chipped*.14;
  ref_ao=chipped*.08+oil*.025;
  cn=mix(cn,gn,chipped*.38);
  ref_normal_scale=1.+chipped*.12;
 }
 float old_rough=clamp(mix(mix(arm.g,.84,asphalt*.55),gr,crushed*.94)-wet*.19+ref_roughness,reference_weathering ? .40:.43,.98);
 float old_ao=clamp(mix(arm.r,1.0,crushed*.82)-seam*.11-ref_ao,.48,1.0);
 vec3 old_normal=mix(cn,gn,crushed*.90);float old_depth=mix(.82,.72,asphalt)*ref_normal_scale;
 vec3 old_albedo=max(col,vec3(.012));
 ROUGHNESS=old_rough;AO=old_ao;NORMAL_MAP=old_normal;NORMAL_MAP_DEPTH=old_depth;ALBEDO=old_albedo;METALLIC=0.0;
 // Exact actual source pixel bounds, calculated in local metres rather than
 // large LV95 float coordinates. No sample outside 800m core. Hard texel
 // qualification prevents a neighboring valid texel coloring dark/void terrain.
 const float sn=.8660254037844386;const float cs=-.5;
 vec2 su=vec2(440.0+(p.x-150.0)*sn+p.y*cs,390.0-(p.x-150.0)*cs+p.y*sn)/800.0;
 if(all(greaterThanEqual(su,vec2(0.0))) && all(lessThan(su,vec2(1.0)))){
  ivec2 ij=ivec2(floor(su*400.0));vec4 hard=texelFetch(measured_rules,ij,0);
  vec2 edge_delta=max(vec2(max(-20.0-p.x,p.x-320.0),abs(p.y)-38.0),vec2(0.0));
  if(hard.r>.99 && length(edge_delta)>=110.0){
   vec4 soft=texture(measured_rules,su);float ow=clamp(soft.a,0.0,1.0);
   if(ow>0.0){
    vec3 geo_n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
    float slope=1.0-abs(geo_n.y);float phase=.68*smoothstep(.15,.85,noise2(p*.19+vec2(world_pos.y*.011)));
    // Existing actual scan spans: Rock Ground 02 3m, Leafy Grass 2m,
    // Rock045 layered/jagged cliff analog 2.4m. Green source color is an
    // uncertain ground-cover visual prior, not mapped meadow/forest semantics.
    float cw=smoothstep(.17,.43,slope);cw=max(cw,soft.b*.45);
    float gw=soft.g*(1.0-smoothstep(.33,.63,slope));
    vec3 rc=quarry_tri(measured_rock_color,world_pos,geo_n,3.0,phase).rgb;
    vec3 gc=quarry_tri(measured_grass_color,world_pos,geo_n,2.0,phase).rgb;
    vec3 cc=quarry_tri(measured_cliff_color,world_pos,geo_n,2.4,phase).rgb;
    vec3 nc=mix(mix(rc,cc,cw),gc,gw);
    float rr=quarry_tri(measured_rock_rough,world_pos,geo_n,3.0,phase).r;
    float grr=quarry_tri(measured_grass_rough,world_pos,geo_n,2.0,phase).r;
    vec4 cdata=quarry_tri(measured_cliff_surface,world_pos,geo_n,2.4,phase);
    float nr=mix(mix(rr,cdata.b,cw),grr,gw);float na=mix(1.0,cdata.a,cw*(1.0-gw));
    vec3 rd=quarry_delta(measured_rock_normal,world_pos,geo_n,3.0,phase);
    vec3 gd=quarry_delta(measured_grass_normal,world_pos,geo_n,2.0,phase);
    vec3 cd=quarry_delta(measured_cliff_surface,world_pos,geo_n,2.4,phase);
    vec3 nd=mix(mix(rd,cd,cw),gd,gw);vec3 world_norm=normalize(geo_n+nd*.85);
    vec3 view_norm=normalize((VIEW_MATRIX*vec4(world_norm,0.0)).xyz);
    vec3 projected_normal=vec3(dot(view_norm,normalize(TANGENT)),dot(view_norm,normalize(BINORMAL)),dot(view_norm,normalize(NORMAL)))*.5+.5;
    // Approximate display-transfer chroma ratio only. No absolute source
    // brightness, no dark/shadow texture color, and preserve PBR luminance.
    if(max(hard.g,hard.b)>.99){
     vec4 prior=texture(measured_chroma,su);vec3 ratio=mix(vec3(1.0),vec3(.8)+prior.rgb*.4,prior.a*.35);
     vec3 luma_vector=vec3(.2126,.7152,.0722);float before=dot(nc,luma_vector);vec3 tinted=nc*ratio;nc=tinted*before/max(dot(tinted,luma_vector),.00001);
    }
    ALBEDO=mix(old_albedo,max(nc,vec3(.012)),ow);ROUGHNESS=mix(old_rough,clamp(nr,.45,.98),ow);AO=mix(old_ao,clamp(na,.5,1.0),ow);
    NORMAL_MAP=mix(old_normal,projected_normal,ow);NORMAL_MAP_DEPTH=mix(old_depth,1.0,ow);
   }
  }
 }
}
