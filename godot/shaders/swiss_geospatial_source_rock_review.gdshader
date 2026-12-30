shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D snow_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D leafy_meadow:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform bool terrain3d_visual_enabled=false;
uniform vec4 terrain3d_visual_extent=vec4(0.0);
uniform vec4 terrain3d_contact_bounds=vec4(0.0);
varying vec3 world_p;
varying vec3 world_n;
#include "res://shaders/swiss_surface_common.gdshaderinc"
// Preserve actual scan reflectance on already existing rock cover;
// do not darken it with synthetic bedding or global macro gain.
vec3 swiss_source_rock_palette(vec3 snow,vec3 rock,vec3 grass,vec3 c,vec3 p,vec3 n){
 if(!swiss_visual_grade||c.y<=0.0)return swiss_palette(snow,rock,grass,c,p,n);
 vec3 k=vec3(.2126,.7152,.0722);
 float macro=swiss_noise(p.xz*.006+vec2(p.y*.002,-p.y*.003));
 float snow_l=dot(snow,k),grass_l=dot(grass,k);
 vec3 snow_c=mix(snow,snow_l*vec3(.91,.97,1.0),.65)*mix(.72,.93,macro);
 // Ground between real tree stands exhibits natural canopy litter,
 // darker sheltered pockets, and sunlit meadow, all in world metres.
 float open_patch=swiss_noise(p.xz*.011)*.64+swiss_noise(p.xz*.0027)*.36;
 float forest_pocket=smoothstep(.43,.73,sin(p.x*.015+cos(p.z*.011))*cos(p.z*.013)*.5+.5);
 forest_pocket*=smoothstep(1050.,1180.,p.y+1000.)*(1.0-smoothstep(1940.,2120.,p.y+1000.))*smoothstep(.72,.86,n.y);
 vec3 meadow=mix(grass,grass_l*vec3(.70,.80,.52),.58)*mix(.67,.83,open_patch);
 vec3 sheltered=grass_l*vec3(.38,.47,.29)*mix(.48,.75,macro);
 vec3 grass_c=mix(meadow,sheltered,forest_pocket*.24);
 // Visible broad terrain shading accentuates existing surveyed facets
 // without adding artificial relief or changing any collision normals.
 float exposure=mix(.82,1.04,smoothstep(.13,.88,macro));
 return (snow_c*c.x+grass_c*c.z)*exposure+rock*c.y;
}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 if (terrain3d_visual_enabled && all(greaterThanEqual(world_p.xz,terrain3d_visual_extent.xy)) && all(lessThan(world_p.xz,terrain3d_visual_extent.zw)) && !(all(greaterThanEqual(world_p.xz,terrain3d_contact_bounds.xy)) && all(lessThan(world_p.xz,terrain3d_contact_bounds.zw)))) discard;
 vec3 n=normalize(world_n);
 vec3 c=swiss_cover(world_p,n);
 float far_m=smoothstep(45.0,210.0,length(VERTEX));
 float b=smoothstep(.16,.84,swiss_noise(world_p.xz*.08));
 vec3 snow=swiss_detail(snow_albedo,world_p.xz,4.0,b,far_m);
 vec3 w=pow(abs(n),vec3(3.0));w/=max(.001,w.x+w.y+w.z);
 vec3 rock=swiss_detail(rock_albedo,world_p.zy,4.5,b,far_m)*w.x+
           swiss_detail(rock_albedo,world_p.xz,4.5,b,far_m)*w.y+
           swiss_detail(rock_albedo,world_p.xy,4.5,b,far_m)*w.z;
 vec3 grass=swiss_detail(grass_albedo,world_p.xz,2.4,b,far_m);
 if(swiss_visual_grade&&c.z>.01)grass=swiss_meadow_photographic(leafy_meadow,world_p.xz,grass,b,far_m);
 ALBEDO=swiss_apply_photo(swiss_source_rock_palette(snow,rock,grass,c,world_p,n),world_p,n,c,far_m);
 vec2 xy=texture(snow_normal,world_p.xz/4.0).xy*c.x+texture(rock_normal,world_p.xz/4.5).xy*c.y+texture(grass_normal,world_p.xz/2.4).xy*c.z;
 xy=xy*2.0-1.0;
 vec3 perturb=vec3(xy.x,0,xy.y);perturb-=n*dot(perturb,n);
 if(swiss_visual_grade){
  vec2 snow_xy=texture(snow_normal,world_p.xz/4.0).xy*2.0-1.0;
  vec2 grass_xy=texture(grass_normal,world_p.xz/2.4).xy*2.0-1.0;
  vec2 gentle=snow_xy*c.x+grass_xy*c.z;
  perturb=vec3(gentle.x,0,gentle.y);
  if(c.y>.015)perturb+=swiss_rock_perturb(rock_normal,world_p,n)*c.y;
  perturb-=n*dot(perturb,n);
 }
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*(swiss_visual_grade?.39:.27)*(1.0-far_m)),0.0)).xyz);
 // Match the exact triplanar projections/rotated blend and distance
 // footprint of the existing source albedo. No new texture or normal gain.
 float rock_r=texture(rock_roughness,world_p.xz/4.5).r;
 if(swiss_visual_grade&&c.y>0.0){
  rock_r=swiss_detail(rock_roughness,world_p.zy,4.5,b,far_m).r*w.x+
         swiss_detail(rock_roughness,world_p.xz,4.5,b,far_m).r*w.y+
         swiss_detail(rock_roughness,world_p.xy,4.5,b,far_m).r*w.z;
 }
 ROUGHNESS=mix(clamp(texture(snow_roughness,world_p.xz/4.0).r*c.x+rock_r*c.y+texture(grass_roughness,world_p.xz/2.4).r*c.z,.60,.99),.9,far_m);
 SPECULAR=swiss_visual_grade?.16:.24;
}
