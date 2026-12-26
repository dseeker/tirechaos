shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D source_atlas:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying flat float source_view;
void vertex(){
 vec3 d=CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz;
 vec3 f=normalize(vec3(d.x,0.,d.z)+vec3(0.,0.,.00001));
 vec3 r=normalize(cross(vec3(0.,1.,0.),f));
 vec3 ax=MODEL_MATRIX[0].xyz/max(length(MODEL_MATRIX[0].xyz),.00001);
 vec3 az=MODEL_MATRIX[2].xyz/max(length(MODEL_MATRIX[2].xyz),.00001);
 float yaw=atan(dot(f,ax),dot(f,az));
 source_view=mod(floor((yaw+.785398+6.283185)/1.570796),4.);
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(r*length(MODEL_MATRIX[0].xyz),0.),vec4(0.,length(MODEL_MATRIX[1].xyz),0.,0.),vec4(f*length(MODEL_MATRIX[2].xyz),0.),MODEL_MATRIX[3]);
 NORMAL=vec3(0.,.6,.8);
}
void fragment(){
 vec4 tex=texture(source_atlas,vec2((clamp(UV.x,.008,.992)+source_view)*.25,UV.y));
 // Actual source needle/bark texture and restrained conifer reflectance,
 // no bright painted terrain forest mask or fake ground shadow sprites.
 ALBEDO=tex.rgb*COLOR.rgb*vec3(.87,.94,.85);
 ALPHA=tex.a;ALPHA_SCISSOR_THRESHOLD=.39;
 ROUGHNESS=.95;
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,.48));
}
