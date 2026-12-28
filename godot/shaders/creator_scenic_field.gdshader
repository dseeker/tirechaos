shader_type spatial;
// Creator's independent optional variant of the existing Trials outdoor
// material. Same photographic inputs/macro blend/far LOD, plus per-vertex
// mown-field shoulder tint. No other trial material is modified.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D scan_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D scan_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D scan_rough:filter_linear_mipmap,repeat_enable;
uniform vec4 tint:source_color=vec4(.50,.54,.60,1.0);
uniform vec4 far_color:source_color=vec4(.31,.36,.38,1.0);
uniform float tile_m=3.0;
uniform vec2 editor_min=vec2(-12.0,-25.0);
uniform vec2 editor_max=vec2(54.0,25.0);
uniform bool editor_guide=true;
varying vec3 world_p;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;}
void fragment(){
 vec2 p=world_p.xz;
 vec2 uv=p/tile_m;
 vec2 rotated=mat2(vec2(.81,.59),vec2(-.59,.81))*uv*.63+vec2(3.2,8.1);
 float dist=distance(world_p,CAMERA_POSITION_WORLD);
 float far_mix=smoothstep(52.0,145.0,dist);
 float macro=noise(p*.022)*.68+noise(p*.067)*.32;
 vec3 a=mix(texture(scan_color,uv).rgb,texture(scan_color,rotated).rgb,.44)*tint.rgb;
 ALBEDO=mix(a,far_color.rgb,far_mix)*mix(.77,1.20,macro)*COLOR.rgb;
 // A mown shoulder just beyond the physical rectangle distinguishes the
 // bounded editor from the non-playable scenery, but vanishes during play.
 // Exact boundary d=0 and interior are untouched; no barrier/decal/collider.
 vec2 outside=max(max(editor_min-p,p-editor_max),vec2(0.0));
 float d=length(outside);
 float margin=smoothstep(.10,.40,d)*(1.0-smoothstep(.90,1.80,d));
 if(editor_guide){ALBEDO=mix(ALBEDO,ALBEDO*vec3(1.35,1.20,.80)+vec3(.025,.018,.007),margin*.82);}
 NORMAL_MAP=texture(scan_normal,uv).rgb;
 NORMAL_MAP_DEPTH=(1.0-far_mix)*.62;
 ROUGHNESS=mix(texture(scan_rough,uv).r,.89,far_mix);
 SPECULAR=.26;
}
