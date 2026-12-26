shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Actual geographically registered aerial evidence supplies landscape-scale
// distribution and color. Existing source-scanned PBR supplies local detail.
uniform sampler2D geo_palette:source_color,repeat_disable,filter_linear_mipmap;
uniform sampler2D geo_mask:repeat_disable,filter_linear_mipmap;
uniform sampler2D geo_detail:repeat_disable,filter_linear_mipmap;
uniform vec2 source_origin=vec2(-1370.,-467.);
uniform vec2 detail_origin=vec2(-210.,-201.);
uniform sampler2D scree_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scree_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scree_rough:repeat_enable,filter_linear_mipmap;
uniform sampler2D cliff_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff_rough:repeat_enable,filter_linear_mipmap;
uniform sampler2D meadow_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D meadow_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D meadow_rough:repeat_enable,filter_linear_mipmap;
uniform bool distant_backdrop=false;
varying vec3 world_p;
varying vec3 world_n;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec3 n=normalize(world_n);vec2 p=world_p.xz;float slope=1.-abs(n.y);
 vec2 uv=(p-source_origin)/2600.;vec3 evidence=texture(geo_mask,uv).rgb;
 float inside=step(0.,uv.x)*step(uv.x,1.)*step(0.,uv.y)*step(uv.y,1.);
 float confidence=evidence.b*inside;
 float vegetation=evidence.r/max(evidence.r+evidence.g,.01);
 float cliff=smoothstep(.12,.52,slope);
 float meadow=vegetation*(1.-smoothstep(.10,.45,slope))*confidence;
 // Missing optical data uses terrain-guided neutral existing PBR, no black or
 // fictitious aerial image. No new displacement or source-geology inference.
 float fallback_meadow=(1.-smoothstep(.025,.20,slope))*(1.-smoothstep(600.,1050.,world_p.y));
 meadow=mix(fallback_meadow,meadow,confidence);
 vec2 warp=vec2(noise(p*.035),noise(p*.048+vec2(12.,7.)))-.5;
 vec2 q=(p+warp*.9)/3.;vec2 guv=(p+warp*.6)/2.;
 vec3 w=pow(abs(n),vec3(3.5));w/=max(.001,w.x+w.y+w.z);
 vec3 v=world_p+vec3(warp.x,0.,warp.y)*1.4;
 vec2 cx=v.zy/5.7,cy=v.xz/5.7,cz=v.xy/5.7;
 vec3 sc=texture(scree_albedo,q).rgb;vec2 sn=texture(scree_normal,q).xy*2.-1.;float sr=texture(scree_rough,q).r;
 vec3 rock=texture(cliff_albedo,cx).rgb*w.x+texture(cliff_albedo,cy).rgb*w.y+texture(cliff_albedo,cz).rgb*w.z;
 float rough=texture(cliff_rough,cx).r*w.x+texture(cliff_rough,cy).r*w.y+texture(cliff_rough,cz).r*w.z;
 vec2 nx=texture(cliff_normal,cx).xy*2.-1.,ny=texture(cliff_normal,cy).xy*2.-1.,nz=texture(cliff_normal,cz).xy*2.-1.;
 vec3 cn=vec3(0.,nx.y,nx.x*sign(n.x))*w.x+vec3(ny.x,0.,ny.y)*w.y+vec3(nz.x*sign(n.z),nz.y,0.)*w.z;
 vec3 col=mix(sc,rock,cliff);vec3 perturb=mix(vec3(sn.x,0.,sn.y),cn,cliff);rough=mix(sr,rough,cliff);
 if(meadow>.01){vec3 grass=texture(meadow_albedo,guv).rgb;vec2 gn=texture(meadow_normal,guv).xy*2.-1.;col=mix(col,grass,meadow);perturb=mix(perturb,vec3(gn.x,0.,gn.y),meadow);rough=mix(rough,texture(meadow_rough,guv).r,meadow);}
 float distance_m=length(CAMERA_POSITION_WORLD-world_p);
 vec3 actual_palette=texture(geo_palette,uv).rgb;
 // Strong registered macro palette on moderate slopes; source scanned
 // triplanar limestone is authoritative on near-vertical walls.
 float source_mix=confidence*(1.-.72*cliff)*mix(.25,.78,smoothstep(20.,240.,distance_m));
 col=mix(col,actual_palette,source_mix);
 vec2 duv=(p-detail_origin)/400.;float edge=clamp(min(min(duv.x,duv.y),min(1.-duv.x,1.-duv.y))/.045,0.,1.);
 float source_residual=(texture(geo_detail,duv).r-.5)*2.;col*=exp(source_residual*.20*edge*(1.-cliff)*smoothstep(4.,60.,distance_m));
 ALBEDO=clamp(col,vec3(.025),vec3(.8));ROUGHNESS=clamp(rough,.63,.95);SPECULAR=.22;
 perturb-=n*dot(perturb,n);NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*.52*(1.-smoothstep(110.,850.,distance_m))),0.)).xyz);
}
