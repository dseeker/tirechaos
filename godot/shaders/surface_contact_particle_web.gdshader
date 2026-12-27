shader_type spatial;
render_mode cull_disabled,blend_mix,depth_draw_never,shadows_disabled;
// Compatibility fallback: CPU particle trajectories + instanced texture atlas.
// No screen/depth texture or Forward+-specific features.
uniform sampler2D particle_atlas:source_color,repeat_disable,filter_linear_mipmap;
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
 float a=src.a*tint.a*opacity_scale*smoothstep(.06,.22,-VERTEX.z);
 if(a<.006){discard;}
 ALBEDO=src.rgb*tint.rgb;ALPHA=a;
 METALLIC=0.;SPECULAR=atlas_row==6?.7:.15;ROUGHNESS=atlas_row==6?.18:(atlas_row==3?.48:.89);
 if(atlas_row==8){EMISSION=src.rgb*tint.rgb*.7;}
 if(atlas_row==6){EMISSION=src.rgb*tint.rgb*.30;ALPHA=clamp(a*1.35,0.,1.);}
}
