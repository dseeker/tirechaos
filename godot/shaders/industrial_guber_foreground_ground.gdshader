shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D concrete_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D aggregate_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D aggregate_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D aggregate_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_rough : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_pos;
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),f.x),f.y);}
vec3 sample2(sampler2D img,vec2 uv,float blend){return mix(texture(img,uv).rgb,texture(img,uv+vec2(.367,.713)).rgb,blend*.70);}
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;}
void fragment(){
 vec2 p=world_pos.xz;
 float macro=noise2(p*.053), detail=noise2(p*.38), blend=smoothstep(.22,.82,noise2(p*.14));
 // Authored material districts follow the actual yard layout. No region is
 // a physical path/obstacle; this only blends independent photographic PBR.
 float offset=(noise2(vec2(p.y*.13,p.x*.036))-.5)*8.0;
 float x=p.x+offset;
 float shoulder=abs(p.y)+(macro-.5)*7.0+(detail-.5)*2.1;
 float aggregate=max(smoothstep(131.,151.,x)*(1.-smoothstep(222.,249.,x)),smoothstep(21.,35.,shoulder));
 float asphalt=smoothstep(29.,47.,x)*(1.-smoothstep(111.,135.,x))*(1.-aggregate);
 vec2 cuv=p/4.5, auv=p/2.2, guv=p/2.0;
 vec3 cc=sample2(concrete_color,cuv,blend), cn=sample2(concrete_normal,cuv,blend), ca=sample2(concrete_arm,cuv,blend);
 vec3 ac=sample2(asphalt_color,auv,blend), an=sample2(asphalt_normal,auv,blend), aa=sample2(asphalt_arm,auv,blend);
 vec3 gc=sample2(aggregate_color,guv,blend), gn=sample2(aggregate_normal,guv,blend), ga=sample2(aggregate_arm,guv,blend);
 // Coarse existing photographed rubble survives in the crushed aggregate
 // district. A full carpet of fine pale pebbles looked synthetic; vary the
 // actual material mixture between compacted fines and rougher rocky beds.
 vec2 ruv=p/1.5;
 vec3 rubble=sample2(gravel_color,ruv,blend), rn=sample2(gravel_normal,ruv,blend);
 float rubble_r=sample2(gravel_rough,ruv,blend).r;
 float compacted_tracks=(1.-smoothstep(1.0,4.0,abs(p.y+(noise2(vec2(p.x*.035,7.))-.5)*8.0)));
 float fines_coverage=mix(.09,.38,smoothstep(.31,.77,noise2(p*.16)+.20*detail+.12*compacted_tracks));
 gc=mix(rubble*.70,gc*.69,fines_coverage);
 gn=mix(rn,gn,fines_coverage);
 ga=mix(vec3(.94,rubble_r,0.),ga,fines_coverage);
 // Offset concrete slab joints and weathered joint aggregate, visible only
 // in actual concrete districts. Physical texture dimensions preserved.
 float row=floor(p.y/4.+.5), stagger=mod(row,2.)*3.0;
 float jx=abs(fract((p.x+stagger+(noise2(vec2(p.y*.38,row*.71))-.5)*.045)/6.+.5)-.5)*6.;
 float jy=abs(fract((p.y+.025*noise2(p*.7))/4.+.5)-.5)*4.;
 float joint=min(jx,jy), px=max(.006,length(fwidth(p))*.70);
 float seam=(1.-smoothstep(.006,.026+px,joint))*min(1.,.026/max(px,.026));
 float broken=(1.-smoothstep(.025,.17+px,joint))*smoothstep(.55,.79,noise2(p*.94)+.16*noise2(p*3.1))*min(1.,.11/max(px,.11));
 cc=mix(cc,cc*.72,broken*.32);cn=mix(cn,gn,broken*.22);ca=mix(ca,ga,broken*.22);
 cc*=1.-seam*.21;ca.r*=1.-seam*.12;
 float slab=hash2(vec2(floor((p.x+stagger)/6.+.5),row));cc*=mix(.91,1.08,slab);
 // Deposited fines around industrial lane margins and gravel transitions.
 // Blend actual material chroma, not painted brown bands or fake relief.
 float fines=smoothstep(.47,.80,noise2(p*.17)+.18*detail)*smoothstep(4.,25.,shoulder);
 ac=mix(ac,gc,fines*.30);an=mix(an,gn,fines*.24);aa=mix(aa,ga,fines*.25);
 float brokenedge=smoothstep(.48,.79,noise2(p*.26)+.2*detail)*4.*asphalt*(1.-asphalt);
 cc=mix(cc,gc,brokenedge*.08);
 vec3 col=mix(mix(cc,ac,asphalt),gc,aggregate);
 vec3 n=mix(mix(cn,an,asphalt),gn,aggregate);
 vec3 arm=mix(mix(ca,aa,asphalt),ga,aggregate);
 // Dust and rubber marks are subtle tribological appearance, not an
 // assumed physical tire track. Keep gravel bright enough for the
 // measured quarry source transition without baked source shadows.
 float oil=smoothstep(.72,.88,noise2(p*.071+vec2(4.,8.))+.18*detail)*(1.-aggregate)*smoothstep(7.,24.,shoulder);
 col*=mix(.88,1.06,macro);col*=1.-oil*.20;
 // At the authored course's actual physical edge match the verified
 // Guber exterior shader's exact d=0 gravel reflectance (0.74*0.87),
 // texture scale and neutral AO. This avoids the pale shoulder ribbon
 // visible in the first actual native review, without altering geometry.
 float edge_m=max(0.,min(min(p.x+20.,320.-p.x),38.-abs(p.y)));
 float edge_match=1.-smoothstep(0.,12.,edge_m);
 col=mix(col,texture(gravel_color,p/1.5).rgb*.6438,edge_match);
 n=mix(n,texture(gravel_normal,p/1.5).rgb,edge_match);
 arm=mix(arm,vec3(1.,texture(gravel_rough,p/1.5).r,0.),edge_match);
 ALBEDO=max(col,vec3(.012));NORMAL_MAP=n;NORMAL_MAP_DEPTH=mix(mix(.92,1.16,aggregate),.68,edge_match);
 AO=clamp(arm.r,.48,1.);ROUGHNESS=mix(clamp(arm.g-oil*.16,.41,.98),clamp(arm.g,.64,.98),edge_match);METALLIC=0.;
 SPECULAR=mix(.5,.21,edge_match);
}
