shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 world_p;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 p=world_p.xz;
 float patina=noise(p*2.7)*0.63+noise(p*15.0)*0.37;
 float rust=smoothstep(0.61,0.82,patina);
 vec3 steel=mix(vec3(0.13,0.15,0.16),vec3(0.23,0.25,0.24),patina);
 ALBEDO=mix(steel,vec3(0.16,0.077,0.035),rust*0.8);
 METALLIC=mix(0.70,0.24,rust);
 ROUGHNESS=mix(0.55,0.90,patina);
}
