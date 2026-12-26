shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D grass_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float sea=1.-smoothstep(-42.45,-41.,p.y);
 vec3 land=texture(grass_color,p.xz/12.).rgb; ALBEDO=mix(land,vec3(.035,.095,.13),sea);
 ROUGHNESS=mix(.96,.27,sea);SPECULAR=mix(.2,.52,sea);
}
