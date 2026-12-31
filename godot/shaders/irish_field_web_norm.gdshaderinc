// Existing real Web source turf PBR only. No added image assets or
// quality downgrade. All source textures already retained in standard PCK.
uniform sampler2D field_normal_0:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D field_normal_1:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D field_orm_0:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D field_orm_1:repeat_enable,filter_linear_mipmap_anisotropic;
vec3 field_normal_decode(vec3 p,float angle){
 vec2 xy=transpose(cover_rotation(angle))*(p.xy*2.-1.);
 xy*=min(1.,.999/max(length(xy),.001));
 return vec3(xy,sqrt(max(.001,1.-dot(xy,xy))));
}
vec3 field_dry_normal(vec4 w,vec2 a,vec2 b){
 float grass=clamp(w.x+w.y,0.,1.);
 return normalize(vec3(0.,0.,1.)*(1.-grass)+w.x*field_normal_decode(texture(field_normal_0,a).rgb,.17)+w.y*field_normal_decode(texture(field_normal_1,b).rgb,-.61));
}
vec2 field_dry_orm(vec4 w,vec2 a,vec2 b){
 float m0=texture(field_orm_0,a).r;
 vec2 m1=texture(field_orm_1,b).rg;
 return vec2(1.,m0)*w.x+m1*w.y+vec2(1.,.93)*w.z+vec2(1.,.84)*w.w;
}
