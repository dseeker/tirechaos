shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
// Actual 2m photographic rubble scan, varied by bounded authored patina.
uniform sampler2D stone_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D stone_rough:repeat_enable,filter_linear_mipmap;
varying vec3 world_p;
varying float local_y;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;local_y=VERTEX.y;}
void fragment(){
 vec2 uv=UV/2.0;
 vec3 scan=texture(stone_color,uv).rgb;
 float l=dot(scan,vec3(.2126,.7152,.0722));
 vec2 p=vec2(dot(world_p.xz,vec2(.73,.68)),world_p.y);
 float weather=.78+noise(p*.23)*.16+noise(p*.83)*.06;
 float base_damp=mix(.72,1.0,smoothstep(.0,1.2,local_y+.22*(noise(p*.68)-.5)));
 ALBEDO=clamp(mix(scan,vec3(l),.66)*vec3(.78,.80,.81)*weather*base_damp,vec3(.025),vec3(.46));
 NORMAL_MAP=texture(stone_normal,uv).rgb;NORMAL_MAP_DEPTH=.72;
 ROUGHNESS=max(.81,texture(stone_rough,uv).r);METALLIC=0.0;SPECULAR=.28;
}
