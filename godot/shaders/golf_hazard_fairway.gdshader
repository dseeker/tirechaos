shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Isolated Golf variant of the existing Trials outdoor material. Actual
// licensed PBR inputs, world-space macro variation and distance fading;
// the authored alternating mowing bands are visual, never grip/score data.
uniform sampler2D scan_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D scan_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D scan_rough:filter_linear_mipmap,repeat_enable;
uniform vec4 tint:source_color=vec4(.55,.65,.45,1.0);
uniform vec4 far_color:source_color=vec4(.22,.32,.21,1.0);
uniform float tile_m=2.4;
uniform float stripe_width_m=4.8;
uniform float stripe_angle=0.0;
uniform float mow_strength=0.0;
uniform float normal_strength=.58;
uniform bool edge_blend_enabled=false;
uniform vec4 course_rect;
uniform sampler2D edge_scan_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D edge_scan_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D edge_scan_rough:filter_linear_mipmap,repeat_enable;
uniform vec4 edge_tint:source_color;
uniform vec4 edge_far:source_color;
varying vec3 world_p;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;}
void fragment(){
 vec2 p=world_p.xz;
 vec2 uv=p/tile_m;
 vec2 rotated=mat2(vec2(.81,.59),vec2(-.59,.81))*uv*.63+vec2(3.2,8.1);
 float dist=distance(world_p,CAMERA_POSITION_WORLD);
 float far_mix=smoothstep(42.0,125.0,dist);
 float macro=noise(p*.022)*.68+noise(p*.067)*.32;
 vec3 a=mix(texture(scan_color,uv).rgb,texture(scan_color,rotated).rgb,.44)*tint.rgb;
 vec2 stripes=vec2(sin(stripe_angle),cos(stripe_angle));
 float cut=sin(dot(p,stripes)*6.283185307/max(.5,stripe_width_m));
 // Keep the band transitions soft enough to be read as differently mown
 // turf, not artificial lanes. Fade in the background to avoid shimmer.
 float mow=mix(-1.0,1.0,smoothstep(-.22,.22,cut));
 ALBEDO=mix(a,far_color.rgb,far_mix)*mix(.82,1.16,macro)*(1.0+mow*mow_strength*(1.0-far_mix));
 NORMAL_MAP=texture(scan_normal,uv).rgb;
 NORMAL_MAP_DEPTH=(1.0-far_mix)*normal_strength;
 ROUGHNESS=mix(texture(scan_rough,uv).r,.89,far_mix);
 if(edge_blend_enabled){
  float edge=min(min(p.x-course_rect.x,course_rect.z-p.x),min(p.y-course_rect.y,course_rect.w-p.y));
  float blend=1.0-smoothstep(.15,1.10+noise(p*.7)*1.20+noise(p*.18)*.65,edge);
  vec2 euv=p/3.2;
  vec2 erot=mat2(vec2(.81,.59),vec2(-.59,.81))*euv*.63+vec2(3.2,8.1);
  vec3 rough=mix(texture(edge_scan_color,euv).rgb,texture(edge_scan_color,erot).rgb,.44)*edge_tint.rgb;
  rough=mix(rough,edge_far.rgb,far_mix)*mix(.82,1.16,macro);
  ALBEDO=mix(ALBEDO,rough,blend);
  NORMAL_MAP=mix(NORMAL_MAP,texture(edge_scan_normal,euv).rgb,blend);
  NORMAL_MAP_DEPTH=mix(NORMAL_MAP_DEPTH,(1.0-far_mix)*.62,blend);
  ROUGHNESS=mix(ROUGHNESS,mix(texture(edge_scan_rough,euv).r,.89,far_mix),blend);
 }
 SPECULAR=.24;
}
