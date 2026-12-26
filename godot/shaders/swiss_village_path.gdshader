shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D dirt:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_roughness:repeat_enable,filter_linear_mipmap;
void fragment(){
 vec3 grain=texture(dirt,UV).rgb;
 // Grassy path reference scan in a cooler damp-earth grade. Taper
 // cutout across shoulder using actual source granular reflectance.
 float edge=smoothstep(.04,.48,COLOR.r);
 float speckle=clamp(dot(grain,vec3(.2126,.7152,.0722))*1.6,0.12,0.86);
 ALPHA=clamp(edge+(speckle-.5)*.4,0.0,1.0);
 ALPHA_SCISSOR_THRESHOLD=.42;
 vec3 earth=grain*vec3(.42,.40,.29);
 ALBEDO=mix(earth*vec3(.73,.88,.62),earth,smoothstep(.18,.70,COLOR.r));
 NORMAL_MAP=texture(dirt_normal,UV).rgb;
 NORMAL_MAP_DEPTH=.55;
 ROUGHNESS=max(.72,texture(dirt_roughness,UV).r);
}
