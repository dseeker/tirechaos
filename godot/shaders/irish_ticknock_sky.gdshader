shader_type sky;
// Actual 2K source sky with preverified distant land masked, not a pasted
// photographed foreground or stretched horizon row. Native only.
uniform sampler2D panorama:source_color,repeat_enable,filter_linear;
uniform float diffuse_ceiling=2.8;
uniform float ibl_balance=.62;
void sky(){
 vec3 c=texture(panorama,SKY_COORDS).rgb;
 if(AT_CUBEMAP_PASS){
  float peak=max(c.r,max(c.g,c.b));
  c*=min(1.,diffuse_ceiling/max(.001,peak))*ibl_balance;
 }
 COLOR=min(c,vec3(40.));
}
