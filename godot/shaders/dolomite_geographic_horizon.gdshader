shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Geographic relief from official DEM. Lowland/forest/rock/snow palette
// inferred from altitude, slope and broad climate variation, NOT measured
// land-cover or aerial photography. Existing regional atlas only seam tint.
uniform sampler2D regional_macro : source_color, filter_linear_mipmap,repeat_disable;
uniform bool has_regional_macro=false;
varying vec3 world_p;
varying vec3 world_n;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 float el=world_p.y+900.0;float steep=1.0-abs(normalize(world_n).y);
 float zone=noise(world_p.xz*.00042)*.65+noise(world_p.xz*.0014+vec2(11.0,7.0))*.35;
 float forest=(1.0-smoothstep(1750.0,2250.0,el+190.0*(zone-.5)))*(1.0-smoothstep(.18,.48,steep));
 float rock=max(smoothstep(2050.0,2550.0,el+180.0*(zone-.5)),smoothstep(.20,.60,steep));
 float snow=smoothstep(2820.0,3290.0,el+120.0*(zone-.5))*(1.0-smoothstep(.35,.76,steep));
 vec3 meadow=mix(vec3(.20,.27,.12),vec3(.30,.34,.19),zone);
 vec3 woods=mix(vec3(.09,.15,.095),vec3(.16,.23,.13),zone);
 vec3 stone=mix(vec3(.34,.34,.315),vec3(.46,.45,.42),zone);
 vec3 albedo=mix(meadow,woods,forest);albedo=mix(albedo,stone,rock);albedo=mix(albedo,vec3(.70,.74,.77),snow*.85);
 if(has_regional_macro){
  float seam=1.0-smoothstep(4180.0,5300.0,max(abs(world_p.x),abs(world_p.z)));
  vec2 cuv=clamp((world_p.xz-vec2(-4213.25,-4201.25))/8402.5,vec2(0.0),vec2(1.0));
  albedo=mix(albedo,texture(regional_macro,cuv).rgb,seam*.88);
 }
 ALBEDO=albedo;ROUGHNESS=.96;SPECULAR=.08;
}
