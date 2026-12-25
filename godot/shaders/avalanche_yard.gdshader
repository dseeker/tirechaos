shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D aggregate_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D aggregate_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D aggregate_rough : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_p;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 uv=world_p.xz/2.7;
 vec3 ac=texture(aggregate_albedo,uv).rgb;
 float aggregate=dot(ac,vec3(0.299,0.587,0.114));
 float macro=noise(world_p.xz*0.12)*0.7+noise(world_p.xz*0.51)*0.3;
 float wear=noise(world_p.xz*0.4+12.0);
 float seam=smoothstep(0.486,0.499,max(abs(fract(world_p.x/6.0+0.5)-0.5),abs(fract(world_p.z/4.5+0.5)-0.5)));
 vec3 concrete=mix(vec3(0.13,0.145,0.15),vec3(0.22,0.22,0.21),macro);
 concrete*=0.76+aggregate*1.25;
 concrete=mix(concrete,concrete*0.75,seam*0.8);
 float paint=(1.0-smoothstep(0.035,0.07,abs(abs(world_p.z)-21.5)))*smoothstep(0.18,0.43,wear);
 ALBEDO=mix(concrete,vec3(0.43,0.27,0.06),paint);
 NORMAL_MAP=texture(aggregate_normal,uv).rgb;
 NORMAL_MAP_DEPTH=0.22;
 ROUGHNESS=mix(0.68,0.95,texture(aggregate_rough,uv).r);
}
