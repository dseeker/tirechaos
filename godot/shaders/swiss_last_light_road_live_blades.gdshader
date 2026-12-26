shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D blade_color:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D blade_normal:hint_normal,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D blade_roughness:repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D blade_scattering:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
void fragment(){
 vec4 photo=texture(blade_color,UV);
 ALPHA=photo.a;ALPHA_SCISSOR_THRESHOLD=.43;
 ALBEDO=photo.rgb;
 ROUGHNESS=clamp(texture(blade_roughness,UV).r,.30,1.);METALLIC=0.;SPECULAR=.28;
 if(!FRONT_FACING){NORMAL=-NORMAL;}
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,.25));
 NORMAL_MAP=texture(blade_normal,UV).rgb;NORMAL_MAP_DEPTH=.65;
 // Measured scattering color from the same photometric leaf source;
 // thin leaf transmission, not a fictional green glow or emission.
 BACKLIGHT=texture(blade_scattering,UV).rgb*.45;
}
