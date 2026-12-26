shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D roles:filter_linear_mipmap,repeat_disable;
uniform sampler2D leafy_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_orm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D sparse_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D sparse_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D sparse_orm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D path_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D path_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D path_orm:filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 world_p;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 uv=world_p.xz/2.; vec2 map_uv=(world_p.xz-vec2(-230.,-70.))/320.;
 vec3 role=texture(roles,map_uv).rgb;
 float g=smoothstep(.22,.80,role.r);float path=smoothstep(.20,.80,role.g);float edge=smoothstep(.3,.85,role.b)*.35;
 vec3 a=mix(texture(leafy_color,uv).rgb,texture(sparse_color,uv).rgb,g);
 vec3 n=mix(texture(leafy_normal,uv).rgb,texture(sparse_normal,uv).rgb,g);
 vec3 ar=mix(texture(leafy_orm,uv).rgb,texture(sparse_orm,uv).rgb,g);
 float road=max(path,edge);vec2 puv=world_p.xz;
 ALBEDO=mix(a,texture(path_color,puv).rgb,road);NORMAL_MAP=mix(n,texture(path_normal,puv).rgb,road);
 NORMAL_MAP_DEPTH=1.;vec3 arm=mix(ar,texture(path_orm,puv).rgb,road);AO=arm.r;ROUGHNESS=clamp(arm.g,.65,1.);METALLIC=0.;SPECULAR=.35;
}
