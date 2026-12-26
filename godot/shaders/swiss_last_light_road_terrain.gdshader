shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Survey road footprint is data, never a stretched photo of the ground.
// Actual CC0 ground PBR scans provide close material reflectance/normal/roughness.
uniform sampler2D source_road_mask:repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D whole_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_arm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D forest_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D forest_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D forest_arm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 world_p;
varying vec3 world_n;
float border(vec2 p,vec4 r,float fade) {
 vec2 e=min(p-r.xy,r.zw-p);return smoothstep(0.0,fade,min(e.x,e.y));
}
vec2 uv_for(vec2 p,vec4 r){return clamp((p-r.xy)/(r.zw-r.xy),vec2(0),vec2(1));}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec3 n=normalize(world_n);
 vec2 p=world_p.xz;
 float dist=length(VERTEX);
 vec4 region=vec4(3520,800,3680,960);
 vec4 world_rect=vec4(-4960,-5280,5280,4960);
 // Actual orthophoto-derived, manually digitized road & verge mask. Native
 // 10cm mask aligns exact surveyed world coordinates. Closest ground never
 // samples the source aerial image as albedo.
 vec3 local=clamp(texture(source_road_mask,uv_for(p,region)).rgb,vec3(0),vec3(1));
 local/=max(.001,dot(local,vec3(1.0)));
 float area=border(p,region,6.0);
 float altitude=world_p.y+1000.;
 float steep=1.0-smoothstep(.48,.78,n.y);
 float sn=smoothstep(2220.,2760.,altitude)*(1.0-steep*.55);
 float rk=max(steep,smoothstep(2020.,2470.,altitude))*(1.0-sn);
 float outside_grass=max(0.0,1.0-rk-sn);
 vec3 outside=vec3(0.,outside_grass,0.);
 vec3 cover=mix(outside,local,area);
 rk*=1.0-area;sn*=1.0-area;
 float road=cover.r;float grass=cover.g;float ground=cover.b;
 float sum=max(.001,road+grass+ground+rk+sn);
 road/=sum;grass/=sum;ground/=sum;rk/=sum;sn/=sum;
 // Material projection uses real provider two-metre PBR scan dimensions.
 vec2 guv=p/2.0;vec2 fuv=p/2.;vec2 tuv=p/1.6;
 vec3 g=texture(gravel_color,guv).rgb;
 vec3 f=texture(forest_color,fuv).rgb;
 vec3 t=texture(grass_color,tuv).rgb;
 vec3 tri=pow(abs(n),vec3(3.0));tri/=max(.001,dot(tri,vec3(1)));
 vec3 r=texture(rock_color,world_p.zy/2.71).rgb*tri.x+texture(rock_color,p/2.71).rgb*tri.y+texture(rock_color,world_p.xy/2.71).rgb*tri.z;
 vec3 s=texture(snow_color,p/3.).rgb;
 vec3 surface=g*road+f*ground+t*grass+r*rk+s*sn;
 // Real geographic macro color only in distant terrain. Unlike the failed
 // previous scene, photographic canopy/road pixels never paint close ground.
 float macro=border(p,world_rect,180.)*smoothstep(105.,250.,dist)*(1.0-area*.94);
 ALBEDO=mix(surface,texture(whole_photo,uv_for(p,world_rect)).rgb*1.12,macro*.86);
 vec3 ga=texture(gravel_arm,guv).rgb;vec3 fa=texture(forest_arm,fuv).rgb;
 float rough=ga.g*road+fa.g*ground+texture(grass_roughness,tuv).r*grass+.86*rk+.87*sn;
 ROUGHNESS=clamp(rough,.45,.99);SPECULAR=.28;
 AO=mix(.92,clamp(ga.r*road+fa.r*ground+grass+rk+sn,0.0,1.0),.80*(1.0-smoothstep(15.,70.,dist)));
 vec2 xy=(texture(gravel_normal,guv).rg*2.-1.)*road+(texture(forest_normal,fuv).rg*2.-1.)*ground+(texture(grass_normal,tuv).rg*2.-1.)*grass+(texture(rock_normal,p/2.71).rg*2.-1.)*rk+(texture(snow_normal,p/3.).rg*2.-1.)*sn;
 vec3 perturb=vec3(xy.x,0,xy.y);perturb-=n*dot(perturb,n);
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*.82*(1.-smoothstep(22.,110.,dist))),0.0)).xyz);
}
