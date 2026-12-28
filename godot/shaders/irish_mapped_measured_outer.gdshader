shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://shaders/regional_landcover_common.gdshaderinc"
#include "res://shaders/irish_mapped_cover.gdshaderinc"
uniform sampler2D normal_0:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_1:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_2:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_3:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_0:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_1:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_2:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_3:repeat_enable,filter_linear_mipmap_anisotropic;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
vec3 normal_decode(vec3 p,float angle){vec2 xy=transpose(cover_rotation(angle))*(p.xy*2.0-1.0);xy*=min(1.0,.999/max(length(xy),.001));return vec3(xy,sqrt(max(.001,1.0-dot(xy,xy))));}
// Explicit native outer-source candidate. The original mapped shader is unchanged.
uniform bool measured_outer_color_enabled=false;
uniform sampler2D measured_outer_chroma:filter_linear,repeat_disable;
uniform vec2 measured_outer_min;
uniform vec2 measured_outer_span;
vec3 outer_source_chroma(vec3 base,vec2 p){
 if(!distant_backdrop || !measured_outer_color_enabled) return base;
 // Exact original mapped landcover rectangle, with visual-only fade outside.
 vec2 q=clamp(p,vec2(-2702.,-330.),vec2(298.,2670.));
 float outside=length(p-q);
 if(outside<=0.) return base;
 vec2 uv=(p-measured_outer_min)/measured_outer_span;
 const float half_pixel=.5/680.;
 if(any(lessThan(uv,vec2(half_pixel)))||any(greaterThan(uv,vec2(1.-half_pixel))))return base;
 vec4 sampled=texture(measured_outer_chroma,uv);
 // Hard valid guard: no interpolated invalid/neutral source color enters.
 if(sampled.a<.99999)return base;
 vec3 src=sampled.rgb*2.;
 vec3 lum_coeff=vec3(.2126,.7152,.0722);
 float lum=dot(base,lum_coeff);
 src*=lum/max(dot(src,lum_coeff),.00001);
 // Provider-qualified macro chroma only, retain old PBR luma/detail exactly.
 return mix(base,src,.35*smoothstep(0.,120.,outside));
}
void fragment(){
 vec4 w=mapped_cover_weights(world_p);vec2 p=cover_domain(world_p.xz);
 vec2 a=terrain_uv(p,metric_scale.x,.17),b=terrain_uv(p,metric_scale.y,-.61),c=terrain_uv(p,metric_scale.z,1.17),d=terrain_uv(p,metric_scale.w,-.31);
 float dist=length(VERTEX);
 if(use_highland_light_field)NORMAL=normalize(mat3(VIEW_MATRIX)*cover_light_normal(world_p,world_n,dist));
 float fade=smoothstep(32.0,115.0,dist);
 float foot=1.0+8.0*smoothstep(12.0,85.0,dist);
 vec3 color=scan_color(w,a,b,c,d,foot);
 // Triplanar rock/gravel on steep physical inclines, consistent source scale.
 vec3 n=abs(normalize(world_n));vec3 tr=pow(n,vec3(5));tr/=dot(tr,vec3(1));
 color+=w.w*(scan_sample(color_3,terrain_uv(world_p.zy,metric_scale.w,-.31),foot)*tr.x+scan_sample(color_3,terrain_uv(world_p.xy,metric_scale.w,-.31),foot)*tr.z-scan_sample(color_3,d,foot)*(tr.x+tr.z));
 ALBEDO=outer_source_chroma(macro_grade(max(color,vec3(0)),world_p,dist,false),world_p.xz);
 SPECULAR=.22;ROUGHNESS=.88;
 if(!distant_backdrop && fade<.99){
  vec3 norm=normalize(w.x*normal_decode(texture(normal_0,a).rgb,.17)+w.y*normal_decode(texture(normal_1,b).rgb,-.61)+w.z*normal_decode(texture(normal_2,c).rgb,1.17)+w.w*normal_decode(texture(normal_3,d).rgb,-.31));
  vec2 m0=texture(orm_0,a).rg,m1=texture(orm_1,b).rg,m2=texture(orm_2,c).rg,m3=texture(orm_3,d).rg;
  if(!highland)m0=vec2(1,m0.r);if(highland)m3=vec2(1,m3.r);
  vec2 orm=m0*w.x+m1*w.y+m2*w.z+m3*w.w;
  NORMAL_MAP=norm*.5+.5;NORMAL_MAP_DEPTH=.75*(1.0-fade)*(1.0-.65*w.w*(1.0-tr.y));
  AO=mix(1.0,orm.r,.55*(1.0-fade));ROUGHNESS=mix(clamp(orm.g,.65,.99),.88,fade);
 }
}
