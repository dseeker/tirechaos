shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D scan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scan_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int map_type = 1;
varying vec3 world_p;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 p=world_p.xz;
 vec3 tex=texture(scan,p/3.5).rgb;
 float h=noise(p*0.33);
 float v=dot(tex,vec3(0.299,0.587,0.114));
 float grain=noise(p*27.0);
 vec3 c=vec3(0.13,0.14,0.15)*(0.65+v*1.2);
 ROUGHNESS=0.83;
 NORMAL_MAP=texture(scan_normal,p/3.5).rgb;
 NORMAL_MAP_DEPTH=0.35;
 if(map_type==1){
   float stripe=(1.0-smoothstep(0.06,0.10,abs(mod(p.y+3.0,6.0)-3.0)))*step(1.5,mod(p.x,7.5));
   c=mix(c,vec3(0.64,0.60,0.48),stripe);
 }else if(map_type==2){
   float vegetation=smoothstep(0.35,0.68,h+0.28*sin(p.y*0.21));
   vec3 moss=texture(grass,p/3.0).rgb;
   c=mix(tex*vec3(0.67,0.72,0.70),moss*0.94,vegetation);
   NORMAL_MAP_DEPTH=0.75;
 }else if(map_type==3){
   float wet=smoothstep(12.5,17.0,abs(p.y))*smoothstep(-2.0,4.0,p.x);
   c=mix(vec3(0.44,0.32,0.16),vec3(0.20,0.14,0.065),wet)*(0.82+0.28*grain+0.20*h);
   ROUGHNESS=mix(0.92,0.49,wet);
   NORMAL_MAP_DEPTH=0.22;
 }else if(map_type==4){
   float panel=max(abs(fract(p.x/4.5+0.5)-0.5),abs(fract(p.y/3.0+0.5)-0.5));
   float seam=smoothstep(0.473,0.5,panel);
   c=mix(vec3(0.13,0.20,0.27),vec3(0.025,0.045,0.075),seam)*(0.85+0.35*v);
   float glow=(1.0-smoothstep(0.025,0.07,abs(abs(p.y)-21.8)));
   EMISSION=vec3(0.035,0.55,0.75)*glow;
   METALLIC=0.62;
   ROUGHNESS=0.38;
 }
 ALBEDO=c;
}
