shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform sampler2D stone_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D stone_arm:repeat_enable,filter_linear_mipmap;
uniform float pale_grade=0.76;
uniform float luminance_gain=1.13;
uniform bool pale_carbonate=false;
void fragment(){
 vec3 c=texture(stone_color,UV).rgb;
 float y=dot(c,vec3(.2126,.7152,.0722));
 // Artistic pale carbonate palette; actual scan texture contrast and UV
 // mapping retained. No unlicensed/literal Dolomite scan claim.
 vec3 graded=mix(c,y*vec3(1.025,1.015,.975),pale_grade)*luminance_gain;
 if(pale_carbonate){
  // Increase carbonate reflectance while retaining genuine photographed
  // local contrast; no artificial emission or sun-independent glow.
  vec3 pale=clamp(.17+y*.93,.17,.73)*vec3(1.025,1.015,.975);
  graded=mix(graded,pale,.82);
 }
 ALBEDO=graded;
 NORMAL_MAP=texture(stone_normal,UV).rgb;
 NORMAL_MAP_DEPTH=.85;
 vec3 arm=texture(stone_arm,UV).rgb;
 AO=mix(.75,1.0,arm.r);ROUGHNESS=clamp(arm.g,.65,.99);METALLIC=0.0;SPECULAR=.17;
}
