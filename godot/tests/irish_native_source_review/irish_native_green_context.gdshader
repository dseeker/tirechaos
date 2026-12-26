shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D green_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D observed_medium_roles:filter_linear_mipmap,repeat_disable;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float sea=1.-smoothstep(-42.45,-41.,p.y);
 // Observed actual 0.1m OPW orthophotos reduced to 10m role weights,
 // not raw aerial diffuse. Unknown outside survey => green PBR fallback.
 vec2 u=(p.xz-vec2(-1230.,-1470.))/vec2(2000.,3000.);float in_bounds=step(0.,u.x)*step(0.,u.y)*step(u.x,1.)*step(u.y,1.);
 vec3 role=texture(observed_medium_roles,u).rgb;float valid=in_bounds*smoothstep(.25,.95,role.b);
 float dry=mix(.055,mix(.055,.37,role.r),valid);float brightness=mix(1.,mix(.65,1.35,role.g),valid);
 // Source map is medium-scale field pattern. Use PBR coarse mip here to
 // avoid repeated high-frequency texture grid over distant measured hills.
 vec3 land=mix(textureLod(green_color,p.xz/1.6,6.).rgb,textureLod(leafy_color,p.xz/2.,6.).rgb,dry)*brightness;
 ALBEDO=mix(land,vec3(.035,.095,.13),sea);ROUGHNESS=mix(.96,.27,sea);SPECULAR=mix(.2,.52,sea);
}
