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
varying vec3 world_pos;
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),f.x),f.y);}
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
 ROUGHNESS=clamp(mix(mix(arm.g,.84,asphalt*.55),gr,crushed*.94)-wet*.19,.43,.98);
 AO=clamp(mix(arm.r,1.0,crushed*.82)-seam*.11,.48,1.0);
 NORMAL_MAP=mix(cn,gn,crushed*.90);
 NORMAL_MAP_DEPTH=mix(.82,.72,asphalt);
 ALBEDO=max(col,vec3(.012));METALLIC=0.0;
}
