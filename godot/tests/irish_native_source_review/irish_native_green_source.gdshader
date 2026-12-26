shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D roles:filter_linear_mipmap,repeat_disable;
uniform sampler2D green_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D green_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D green_ao:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D green_rough:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_orm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D path_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D path_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D path_orm:filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 world_p;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 uv=world_p.xz/1.6;vec2 leaf_uv=world_p.xz/2.;vec2 map_uv=(world_p.xz-vec2(-230.,-70.))/320.;
 vec3 role=texture(roles,map_uv).rgb;
 // Aerial source north G/R 1.65, central mown field 1.29. The measured
 // green PBR fallback G/R 1.80 and photographed Leafy Grass G/R .69 blend
 // at .055-.27 reproduces this relative hue range without direct aerial RGB.
 // This is a material source comparison, not new role/vegetation placement.
 float mown=smoothstep(.57,.77,role.r);float drier=mix(.055,.27,mown);
 float relative_field=mix(1.,1.16,mown);
 float road=max(smoothstep(.20,.80,role.g),smoothstep(.3,.85,role.b)*.35);
 vec3 a=mix(texture(green_color,uv).rgb,texture(leafy_color,leaf_uv).rgb,drier)*relative_field;
 vec3 n=mix(texture(green_normal,uv).rgb,texture(leafy_normal,leaf_uv).rgb,drier);
 vec3 ar=mix(vec3(texture(green_ao,uv).r,texture(green_rough,uv).r,0.),texture(leafy_orm,leaf_uv).rgb,drier);
 vec2 puv=world_p.xz; ALBEDO=mix(a,texture(path_color,puv).rgb,road);NORMAL_MAP=mix(n,texture(path_normal,puv).rgb,road);
 NORMAL_MAP_DEPTH=1.;vec3 arm=mix(ar,texture(path_orm,puv).rgb,road);AO=arm.r;ROUGHNESS=clamp(arm.g,.65,1.);METALLIC=0.;SPECULAR=.35;
}
