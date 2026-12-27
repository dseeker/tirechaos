shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx,cull_disabled,blend_mix,depth_draw_never,shadows_disabled;
uniform sampler2D source_gravel_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D source_gravel_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D source_forest_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D source_forest_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D source_grass_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D source_grass_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 world_p;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 uv=world_p.xz/2.;
 float gravel_flag=COLOR.r;
 float grass_flag=COLOR.g;
 float strength=COLOR.b;
 vec3 source;
 float roughness;
 if(gravel_flag>.5){source=texture(source_gravel_color,uv).rgb;roughness=texture(source_gravel_roughness,uv).r;}
 else if(grass_flag>.5){source=texture(source_grass_color,uv).rgb;roughness=texture(source_grass_roughness,uv).r;}
 else{source=texture(source_forest_color,uv).rgb;roughness=texture(source_forest_roughness,uv).r;}
 // The genuine underlying scan stays visible. Subtle authored
 // disturbed surface reflectance, no invented measured tread imprint.
 float across=1.-smoothstep(.66,1.,abs(UV.x*2.-1.));
 float ends=COLOR.a>.5?sin(clamp(UV.y,0.,1.)*PI):1.;
 ALBEDO=source*mix(.90,.72,clamp(strength*2.,0.,1.));
 ROUGHNESS=clamp(roughness+.04,.50,1.);METALLIC=0.;SPECULAR=.28;
 ALPHA=clamp(across*ends*strength,0.,.28);
}
