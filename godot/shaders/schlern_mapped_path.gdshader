shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_disabled,depth_draw_opaque;
uniform sampler2D dirt:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_roughness:repeat_enable,filter_linear_mipmap;
void fragment(){
 vec3 source=texture(dirt,UV).rgb;
 float l=dot(source,vec3(.2126,.7152,.0722));
 float irregular=clamp((l-.25)*.21,-.055,.055);
 float edge=smoothstep(.02,.56,COLOR.r+irregular);
 ALPHA=edge*(1.0-smoothstep(155.0,245.0,length(VERTEX)))*.91;
 ALBEDO=mix(source,l*vec3(1.04,1.0,.95),.80)*.89;
 NORMAL_MAP=texture(dirt_normal,UV).rgb;NORMAL_MAP_DEPTH=.45;
 ROUGHNESS=max(.76,texture(dirt_roughness,UV).g);
}
