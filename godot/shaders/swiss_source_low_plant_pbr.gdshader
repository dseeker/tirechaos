shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
// Original complete provider mesh and imported original PBR maps. Only the
// bounded existing solver-contact press changes the visual leaf geometry.
uniform sampler2D source_albedo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform vec4 source_color_factor:source_color=vec4(1.);
uniform float source_alpha_cutoff=.5;
uniform vec3 source_root_local=vec3(0.);
uniform sampler2D source_normal:hint_normal,repeat_disable,filter_linear_mipmap_anisotropic;
uniform bool source_normal_enabled=false;
uniform sampler2D source_roughness:repeat_disable,filter_linear_mipmap_anisotropic;
uniform bool source_roughness_enabled=false;
uniform int source_roughness_channel=1;
uniform float source_roughness_factor=1.;
uniform sampler2D source_ao:repeat_disable,filter_linear_mipmap_anisotropic;
uniform bool source_ao_enabled=false;
uniform int source_ao_channel=0;
uniform int contact_press_count=0;
uniform vec4 contact_press_centers[8];
uniform vec2 contact_press_directions[8];
uniform vec2 contact_press_half_size=vec2(.24,.20);
void vertex(){
 if(contact_press_count>0){
  vec3 root=(MODEL_MATRIX*vec4(source_root_local,1.)).xyz;
  vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
  float best=0.;vec2 direction=vec2(0.);
  for(int i=0;i<8;i++){
   if(i>=contact_press_count)break;
   vec2 d=contact_press_directions[i];vec2 side=vec2(-d.y,d.x);
   vec2 p=root.xz-contact_press_centers[i].xy;
   vec2 q=vec2(dot(p,d),dot(p,side))/max(vec2(.01),contact_press_half_size);
   float weight=(1.-smoothstep(.20,1.,length(q)))*contact_press_centers[i].z;
   if(weight>best){best=weight;direction=d;}
  }
  float h=max(0.,wp.y-root.y);
  VERTEX+=inverse(mat3(MODEL_MATRIX))*vec3(direction.x*.72,-.57,direction.y*.72)*h*best;
 }
}
void fragment(){
 vec4 photo=texture(source_albedo,UV)*source_color_factor;
 ALPHA=photo.a;ALPHA_SCISSOR_THRESHOLD=source_alpha_cutoff;
 ALBEDO=photo.rgb;METALLIC=0.;SPECULAR=.28;
 ROUGHNESS=source_roughness_factor;
 if(source_roughness_enabled){ROUGHNESS*=texture(source_roughness,UV)[clamp(source_roughness_channel,0,3)];}
 if(source_ao_enabled){AO=texture(source_ao,UV)[clamp(source_ao_channel,0,3)];}
 if(!FRONT_FACING){NORMAL=-NORMAL;}
 if(source_normal_enabled){NORMAL_MAP=texture(source_normal,UV).rgb;}
}
