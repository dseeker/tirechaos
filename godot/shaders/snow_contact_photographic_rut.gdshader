shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_burley;
uniform sampler2D powder_map : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D fresh_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D fresh_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D fresh_roughness : repeat_enable, filter_linear_mipmap;
uniform sampler2D compacted_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D compacted_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D compacted_roughness : repeat_enable, filter_linear_mipmap;
varying vec4 mark;
varying vec3 world_p;
void vertex(){mark=COLOR;world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 float across=abs(UV.x*2.0-1.0);
 float compact=mark.r; float ice=mark.g;
 float edge=1.0-smoothstep(.55,1.0,across);
 float shoulder=smoothstep(.40,.63,across)*(1.0-smoothstep(.69,.97,across));
 float tread=smoothstep(.58,.93,abs(sin(UV.y*42.0+across*7.0)));
 float ends=smoothstep(0.0,.18,UV2.y)*(1.0-smoothstep(.82,1.0,UV2.y));
 vec3 tex=texture(powder_map,UV*vec2(1.3,1.8)).rgb;
 vec3 trough=mix(vec3(.44,.49,.54),vec3(.17,.22,.28),compact);
 vec3 snow=mix(trough,vec3(.60,.66,.72),shoulder*.55);
 snow*=mix(.78,1.03,tex.r)*mix(.90,1.01,tread);
 // Retain original hard-ice branch exactly; loose powder is separate.
 if(ice>.5){
  ALBEDO=mix(snow,vec3(.48,.58,.67)*mix(.95,1.01,tread),ice);
  ROUGHNESS=mix(mix(.91,.70,compact),.30,ice);
  SPECULAR=mix(.18,.42,ice);
  ALPHA=edge*mix(.36,.72,compact)*mix(1.0,.43,ice)*ends;
 }else{
  float berm=smoothstep(.34,.66,across)*(1.0-smoothstep(.71,.99,across));
  float compression=(1.0-smoothstep(.32,.68,across))*compact;
  vec2 p=world_p.xz/2.0;
  vec3 fresh=texture(fresh_albedo,p).rgb;
  vec3 packed=texture(compacted_albedo,p).rgb;
  ALBEDO=mix(fresh,packed,.55*compression)*mix(.88,.72,compression)*mix(1.0,1.06,berm);
  float fresh_rough=texture(fresh_roughness,p).r;
  float packed_rough=texture(compacted_roughness,p).r;
  ROUGHNESS=clamp(mix(fresh_rough,packed_rough,.55*compression)-.10*compression,.52,.99);
  SPECULAR=.20;
  // Reconstruct source world-XZ normal perturbation in view space, so no
  // missing mesh UV tangent or diagonal datum rotation changes the scan.
  vec2 nxy=mix(texture(fresh_normal,p).xy,texture(compacted_normal,p).xy,.55*compression)*2.0-1.0;
  vec3 world_normal=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
  vec3 grain=vec3(nxy.x,0.0,nxy.y);
  grain-=world_normal*dot(grain,world_normal);
  NORMAL=normalize((VIEW_MATRIX*vec4(normalize(world_normal+grain*mix(.45,.23,compression)),0.0)).xyz);
  ALPHA=(1.0-smoothstep(.80,1.0,across))*mix(.48,.77,max(compression,berm))*ends;
 }
}
