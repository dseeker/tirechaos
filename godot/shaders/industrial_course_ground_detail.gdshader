shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D gravel_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float asphalt_scale_m=3.0;
uniform float concrete_scale_m=4.5;
uniform float gravel_scale_m=1.5;
uniform bool reference_weathering=false;
varying vec3 world_pos;
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),f.x),f.y);}
vec3 decode_n(vec3 encoded){return normalize(encoded*2.0-1.0);}
vec3 encode_n(vec3 n){return normalize(n)*.5+.5;}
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
 // Retain original material zone; irregular weathered transition within the existing band.
 float edge_variation=(noise2(p*.21)-.5)*2.5;
 float asphalt=smoothstep(50.,62.,p.x+edge_variation)*(1.0-smoothstep(93.,105.,p.x+edge_variation));
 vec2 av=p/asphalt_scale_m;
 vec2 av2=vec2(-av.y,av.x)+vec2(.371,.693);
 float patch=smoothstep(.22,.80,noise2(p*.17+vec2(4.,13.)))*.83;
 vec3 ac=mix(texture(asphalt_color,av).rgb,texture(asphalt_color,av2).rgb,patch);
 vec3 aa_pbr=mix(texture(asphalt_arm,av).rgb,texture(asphalt_arm,av2).rgb,patch);
 vec3 an1=decode_n(texture(asphalt_normal,av).rgb);
 vec3 an2=decode_n(texture(asphalt_normal,av2).rgb);
 // Undo UV rotation for tangent-space vectors before combining the scans.
 an2.xy=vec2(an2.y,-an2.x);
 vec3 an=encode_n(mix(an1,an2,patch));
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
 col=mix(col,ac*mix(.89,1.08,broad)*mix(.94,1.04,mottled),asphalt);
 arm=mix(arm,aa_pbr,asphalt);
 cn=encode_n(mix(decode_n(cn),decode_n(an),asphalt));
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
  col*=mix(.91,1.05,slab_id*(1.-crushed)*(1.-asphalt)+.5*max(crushed,asphalt));
  ref_roughness=-oil*.22+repair*.04+chipped*.14;
  ref_ao=chipped*.08+oil*.025;
  cn=mix(cn,gn,chipped*.38);
  ref_normal_scale=1.+chipped*.12;
 }
 ROUGHNESS=clamp(mix(arm.g,gr,crushed*.94)-wet*.19+ref_roughness,reference_weathering ? .40:.43,.98);
 AO=clamp(mix(arm.r,1.0,crushed*.82)-seam*.11-ref_ao,.48,1.0);
 NORMAL_MAP=mix(cn,gn,crushed*.90);
 NORMAL_MAP_DEPTH=mix(.82,1.,asphalt)*ref_normal_scale;
 ALBEDO=max(col,vec3(.012));METALLIC=0.0;
}
