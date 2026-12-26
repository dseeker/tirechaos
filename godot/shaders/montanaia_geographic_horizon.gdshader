shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D far_optical:source_color,repeat_disable,filter_linear_mipmap;
uniform bool has_optical=false;
uniform vec2 source_center=vec2(0.);
varying vec3 world_p;
varying vec3 world_n;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec3 n=normalize(world_n);
 float slope=1.-abs(n.y),alt=world_p.y+1100.;
 float rock=max(smoothstep(.15,.55,slope),smoothstep(1850.,2300.,alt));
 vec3 base=mix(vec3(.085,.132,.068),vec3(.30,.29,.26),rock);
 if(has_optical){
  vec4 photo=texture(far_optical,(world_p.xz-source_center+vec2(12000.))/24000.);
  float l=dot(photo.rgb,vec3(.2126,.7152,.0722));
  vec3 chroma=mix(vec3(l)*vec3(1.02,1.,.96),photo.rgb,1.-.72*rock);
  vec3 normalized_color=clamp(chroma*(.18+.82*rock)/max(l,.06),vec3(.035),vec3(.36));
  base=mix(base,normalized_color,photo.a*.68);
 }
 ALBEDO=base;ROUGHNESS=.96;SPECULAR=.08;
}
