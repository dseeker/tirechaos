shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D plant_color:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D plant_normal:hint_normal,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D plant_arm:repeat_disable,filter_linear_mipmap_anisotropic;
void fragment(){
 vec4 col=texture(plant_color,UV);
 vec3 arm=texture(plant_arm,UV).rgb;
 ALPHA=col.a;ALPHA_SCISSOR_THRESHOLD=.34;
 ALBEDO=col.rgb;
 AO=arm.r;ROUGHNESS=clamp(arm.g,.5,1.);METALLIC=arm.b;
 NORMAL_MAP=texture(plant_normal,UV).rgb;NORMAL_MAP_DEPTH=.65;
 if(!FRONT_FACING){NORMAL=-NORMAL;}
 BACKLIGHT=ALBEDO*.07;
}
