shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_burley;
uniform sampler2D earth_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D earth_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D earth_roughness : repeat_enable, filter_linear_mipmap;
varying vec3 world_p;
varying float strength;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;strength=COLOR.r;}
void fragment(){
 float across=abs(UV.x*2.0-1.0);
 float shoulder=smoothstep(.35,.68,across)*(1.0-smoothstep(.72,1.0,across));
 float compact=(1.0-smoothstep(.32,.68,across))*strength;
 vec2 p=world_p.xz/2.0;
 vec3 photo=texture(earth_albedo,p).rgb;
 ALBEDO=photo*mix(1.0,.65,compact)*mix(1.0,1.08,shoulder);
 ROUGHNESS=clamp(texture(earth_roughness,p).r-.10*compact,.60,.99);
 SPECULAR=.15;
 vec2 nxy=texture(earth_normal,p).xy*2.0-1.0;
 vec3 world_normal=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
 vec3 grain=vec3(nxy.x,0,nxy.y);grain-=world_normal*dot(grain,world_normal);
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(world_normal+grain*mix(.45,.22,compact)),0.0)).xyz);
 ALPHA=(1.0-smoothstep(.78,1.0,across))*mix(.24,.78,max(compact,shoulder*strength));
}
