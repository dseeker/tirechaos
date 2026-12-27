shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D blade_color:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D blade_normal:hint_normal,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D blade_roughness:repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D blade_scattering:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
// Native explicit real ground contact marks. No effect with count zero.
uniform int contact_press_count=0;
uniform vec4 contact_press_centers[8];
uniform vec2 contact_press_directions[8];
uniform vec2 contact_press_half_size=vec2(.24,.20);
void vertex(){
 if(contact_press_count>0){
  vec3 root=(MODEL_MATRIX*vec4(0.,0.,0.,1.)).xyz;
  vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
  float best=0.;vec2 press_dir=vec2(0.);
  for(int i=0;i<8;i++){
   if(i>=contact_press_count)break;
   vec2 d=contact_press_directions[i];vec2 side=vec2(-d.y,d.x);
   vec2 p=root.xz-contact_press_centers[i].xy;
   vec2 q=vec2(dot(p,d),dot(p,side))/max(vec2(.01),contact_press_half_size);
   float weight=(1.-smoothstep(.20,1.,length(q)))*contact_press_centers[i].z;
   if(weight>best){best=weight;press_dir=d;}
  }
  // Existing measured authored blade roots stay seated. Only raised
  // source leaf geometry bends and recovers; material/opacity unchanged.
  float tip_h=max(0.,wp.y-root.y);
  vec3 offset=vec3(press_dir.x*.72,-.57,press_dir.y*.72)*tip_h*best;
  VERTEX+=inverse(mat3(MODEL_MATRIX))*offset;
 }
}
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
