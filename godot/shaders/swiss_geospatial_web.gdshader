shader_type spatial;
render_mode diffuse_lambert,specular_disabled;
uniform sampler2D snow_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D leafy_meadow:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform bool terrain3d_visual_enabled=false;
uniform vec4 terrain3d_visual_extent=vec4(0.0);
uniform vec4 terrain3d_contact_bounds=vec4(0.0);
varying vec3 world_p;
varying vec3 world_n;
#include "res://shaders/swiss_surface_common.gdshaderinc"
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 if (terrain3d_visual_enabled && all(greaterThanEqual(world_p.xz,terrain3d_visual_extent.xy)) && all(lessThan(world_p.xz,terrain3d_visual_extent.zw)) && !(all(greaterThanEqual(world_p.xz,terrain3d_contact_bounds.xy)) && all(lessThan(world_p.xz,terrain3d_contact_bounds.zw)))) discard;
 vec3 n=normalize(world_n);
 vec3 c=swiss_cover(world_p,n);
 float far_m=smoothstep(28.0,145.0,length(VERTEX));
 float b=smoothstep(.16,.84,swiss_noise(world_p.xz*.08));
 vec3 snow=swiss_detail(snow_albedo,world_p.xz,4.0,b,far_m);
 vec3 rock=swiss_detail(rock_albedo,world_p.xz,4.5,b,far_m);
 if(swiss_visual_grade&&c.y>.10){
  vec3 w=pow(abs(n),vec3(3.0));w/=max(.001,w.x+w.y+w.z);
  rock=swiss_detail(rock_albedo,world_p.zy,4.5,b,far_m)*w.x+rock*w.y+swiss_detail(rock_albedo,world_p.xy,4.5,b,far_m)*w.z;
 }
 vec3 grass=swiss_detail(grass_albedo,world_p.xz,2.4,b,far_m);
 if(swiss_visual_grade&&c.z>.01)grass=swiss_meadow_photographic(leafy_meadow,world_p.xz,grass,b,far_m);
 ALBEDO=swiss_apply_photo(swiss_palette(snow,rock,grass,c,world_p,n),world_p,n,c,far_m);
 vec2 xy=mix(texture(snow_normal,world_p.xz/4.0).xy,texture(rock_normal,world_p.xz/4.5).xy,c.y)*2.0-1.0;
 vec3 perturb=vec3(xy.x,0,xy.y);perturb-=n*dot(perturb,n);
 if(swiss_visual_grade){
  vec2 snow_xy=texture(snow_normal,world_p.xz/4.0).xy*2.0-1.0;
  vec2 grass_xy=texture(grass_normal,world_p.xz/2.4).xy*2.0-1.0;
  vec2 gentle=snow_xy*c.x+grass_xy*c.z;
  perturb=vec3(gentle.x,0,gentle.y);
  if(c.y>.015)perturb+=swiss_rock_perturb(rock_normal,world_p,n)*c.y;
  perturb-=n*dot(perturb,n);
 }
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*(swiss_visual_grade?.29:.18)*(1.0-far_m)*(swiss_visual_grade?1.0:(c.x+c.y))),0.0)).xyz);
 ROUGHNESS=.89;
}
