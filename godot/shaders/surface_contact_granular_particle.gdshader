shader_type spatial;
render_mode cull_disabled,blend_mix,depth_draw_never,shadows_disabled;
// GPU-instanced atlas billboard, driven by real source event CPU state.
// Native Forward+ reverse-Z soft proximity fade, no screen color copy.
uniform sampler2D particle_atlas:source_color,repeat_disable,filter_linear_mipmap;
uniform sampler2D depth_tex:hint_depth_texture,repeat_disable,filter_nearest;
uniform float proximity_m=.12;
uniform bool soft_fade=true;
uniform int atlas_row=0;
uniform float opacity_scale=1.;
varying vec4 tint;
varying float frame_id;
void vertex(){
 tint=COLOR;frame_id=INSTANCE_CUSTOM.w;
 vec3 dim=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
 vec3 velocity=INSTANCE_CUSTOM.xyz*2.-1.;
 vec2 along=(VIEW_MATRIX*vec4(velocity,0.)).xy;
 if(dot(along,along)<.00001){along=vec2(0.,1.);}
 along=normalize(along);vec2 across=vec2(along.y,-along.x);
 MODELVIEW_MATRIX=mat4(vec4(across*dim.x,0.,0.),vec4(along*dim.y,0.,0.),vec4(0.,0.,dim.z,0.),VIEW_MATRIX*MODEL_MATRIX[3]);
}
void fragment(){
 vec2 uv=(vec2(clamp(floor(frame_id*4.),0.,3.),float(atlas_row))+clamp(UV,vec2(.5/96.),vec2(95.5/96.)))/vec2(4.,10.);
 vec4 src=texture(particle_atlas,uv);
 float silhouette=(atlas_row==1||atlas_row==3)?pow(src.a,.72):src.a;
 float a=silhouette*tint.a*opacity_scale;
 if(soft_fade){
  float z=texture(depth_tex,SCREEN_UV).x;
  vec4 view_depth=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
  float gap=VERTEX.z-view_depth.z/max(.000001,view_depth.w);
  // Only explicitly tagged additional dry leaf/grain particles use
  // a narrow physical ground proximity fade; base particles remain exact.
  float fade_m=(fract(frame_id*4.)>.65 && (atlas_row==1||atlas_row==2))?min(proximity_m,.025):proximity_m;
  a*=smoothstep(0.,fade_m,gap);
 }
 // Also avoid filling the low camera foreground with near-plane cards.
 a*=smoothstep(.06,.22,-VERTEX.z);
 if(a<.006){discard;}
 ALBEDO=src.rgb*tint.rgb;ALPHA=a;
 METALLIC=0.;SPECULAR=atlas_row==6?.7:.15;ROUGHNESS=atlas_row==6?.18:.89;
 // Material-specific PBR readability without adding artificial light.
 // Wet source soil reflects real scene light; leaf color remains actual atlas.
 if(atlas_row==1){ALBEDO=min(ALBEDO*1.22,vec3(1.));SPECULAR=.25;ROUGHNESS=.72;}
 if(atlas_row==3){ALBEDO=mix(ALBEDO,vec3(.20,.135,.075),.20);SPECULAR=.78;ROUGHNESS=.25;}
 if(atlas_row==8){EMISSION=src.rgb*tint.rgb*.7;}
 if(atlas_row==6){EMISSION=src.rgb*tint.rgb*.30;ALPHA=clamp(a*1.35,0.,1.);}
}
