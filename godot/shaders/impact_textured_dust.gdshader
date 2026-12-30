shader_type spatial;
render_mode cull_disabled,blend_mix,depth_draw_never,shadows_disabled,diffuse_burley,specular_disabled;
// Existing authored dust alpha atlas row (four shapes, not a fluid scan).
// CPU particle custom rotation/age/frame preserve real emitter motion.
// Optical-depth weight normalized from exact 96x96 source dust masks
// (mean pow(alpha,.62)=.11086388285) versus released radial mask
// (mean pow(1-dot(uv,uv),2.1)=.25335422708). No ground gust gain.
const float AIRBORNE_DUST_OPTICAL_DEPTH_NORMALIZATION=2.285273;
uniform sampler2D particle_atlas:source_color,repeat_disable,filter_linear_mipmap;
uniform sampler2D depth_tex:hint_depth_texture,repeat_disable,filter_nearest;
uniform vec4 tint:source_color=vec4(.67,.62,.54,.24);
uniform bool ground_gust=false;
uniform float opacity=.24;
uniform float phase=0.;
varying float frame_id;
varying float particle_age;
void vertex(){
 frame_id=ground_gust?0.:clamp(INSTANCE_CUSTOM.z,0.,.999);
 particle_age=ground_gust?phase:clamp(INSTANCE_CUSTOM.y,0.,1.);
 if(!ground_gust){
  vec3 dim=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
  float rot=INSTANCE_CUSTOM.x;float c=cos(rot),s=sin(rot);
  float grow=mix(.72,1.14,smoothstep(0.,.65,particle_age));
  vec3 right=INV_VIEW_MATRIX[0].xyz*c+INV_VIEW_MATRIX[1].xyz*s;
  vec3 up=INV_VIEW_MATRIX[1].xyz*c-INV_VIEW_MATRIX[0].xyz*s;
  MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(right*dim.x*grow,0.),vec4(up*dim.y*grow,0.),vec4(INV_VIEW_MATRIX[2].xyz*dim.z,0.),MODEL_MATRIX[3]);
 }
}
void fragment(){
 vec2 uv=clamp(UV,vec2(.5/96.),vec2(95.5/96.));
 vec4 src=texture(particle_atlas,(vec2(floor(frame_id*4.),0.)+uv)/vec2(4.,10.));
 float a=pow(src.a,.62);
 if(ground_gust){
  // Two distinct sparse source masses rather than a radial ring.
  vec2 shifted=clamp(vec2(uv.x*.82+.10,uv.y*.88+.08),vec2(.5/96.),vec2(95.5/96.));
  vec4 second=texture(particle_atlas,(vec2(2.,0.)+shifted)/vec2(4.,10.));
  a=max(a*.78,pow(second.a,.72)*.66)*opacity;
 }else{
  // Preserve the irregular alpha silhouette, but compensate its smaller
  // integrated optical weight without linear alpha clipping/emission.
  float raw_alpha=clamp(a*tint.a*COLOR.a,0.,.999);
  a=1.-pow(1.-raw_alpha,AIRBORNE_DUST_OPTICAL_DEPTH_NORMALIZATION);
 }
 float z=texture(depth_tex,SCREEN_UV).x;
 vec4 dz=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
 float gap=VERTEX.z-dz.z/max(.000001,dz.w);
 a*=smoothstep(0.,.055,gap)*smoothstep(.06,.20,-VERTEX.z);
 if(a<.004){discard;}
 if(!ground_gust){NORMAL=vec3(0.,0.,1.);}
 ALBEDO=tint.rgb*mix(.60,1.,src.r);ROUGHNESS=1.;SPECULAR=0.;ALPHA=clamp(a,0.,1.);
}
