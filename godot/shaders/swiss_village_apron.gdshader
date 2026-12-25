shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D albedo_map:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D roughness_map:repeat_enable,filter_linear_mipmap;
void fragment(){
 vec3 tex=texture(albedo_map,UV).rgb;
 float luma=dot(tex,vec3(.2126,.7152,.0722));
 ALPHA=clamp(smoothstep(.04,.65,COLOR.r)+(luma-.5)*.24,0.0,1.0);
 ALPHA_SCISSOR_THRESHOLD=.38;
 ALBEDO=tex*vec3(.67,.69,.59);
 NORMAL_MAP=texture(normal_map,UV).rgb; NORMAL_MAP_DEPTH=.65;
 ROUGHNESS=max(.72,texture(roughness_map,UV).r);
}
