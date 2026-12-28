shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx,blend_mix,depth_draw_opaque;
// Original procedural sand grain, with existing CC0 Ground037 micro relief.
// This art does not create physical deformation. Actual hazard = r < 1.25m.
uniform sampler2D soil_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D soil_roughness:filter_linear_mipmap,repeat_enable;
uniform float variant=0.0;
varying vec3 world_p;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;}
void fragment(){
 float r=length(UV);float angle=atan(UV.y,UV.x);float wav=sin(angle*5.0+variant)*.013+sin(angle*9.0+variant*.63)*.012;
 float edge=clamp(.984+wav,.95,1.0);float lip=smoothstep(.70,.92,r)*(1.0-smoothstep(.92,1.0,r));
 float micro=noise(world_p.xz*115.0);float small=noise(world_p.xz*19.0);float wide=noise(world_p.xz*3.8);
 float detail=1.0-smoothstep(12.0,38.0,distance(world_p,CAMERA_POSITION_WORLD));
 // Deliberately non-emissive beige sand; darker apparent bowl rim and
 // fine, subtle rake wash avoid the original uniformly white disc.
 float rake=sin((world_p.z+wide*.018)*94.0)*.023*detail;
 vec3 sand=vec3(.77,.68,.49)*(.86+.12*wide+.08*small+.07*(micro-.5)*detail+rake);
 ALBEDO=mix(sand,sand*.78,lip*.70);NORMAL_MAP=texture(soil_normal,world_p.xz*.75).rgb;NORMAL_MAP_DEPTH=.12*detail;
 ROUGHNESS=mix(.87,texture(soil_roughness,world_p.xz*.75).r,.30);SPECULAR=.08;
 ALPHA=1.0-smoothstep(edge-.040,edge+.007,r);
}
