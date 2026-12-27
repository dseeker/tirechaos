shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D source_atlas: source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying flat float source_yaw;
varying flat float source_elevation;
void vertex() {
 float h=length(MODEL_MATRIX[1].xyz);
 vec3 root=MODEL_MATRIX[3].xyz;
 vec3 pivot=root+vec3(0.0,h*0.5,0.0);
 // Orthographic aerial/diagnostic cameras and directional shadow cameras
 // use their true parallel viewing direction instead of a fictitious fan.
 vec3 f=abs(PROJECTION_MATRIX[3][3])>0.5 ? normalize(INV_VIEW_MATRIX[2].xyz) : normalize(CAMERA_POSITION_WORLD-pivot);
 vec3 horizontal=vec3(f.x,0.0,f.z);
 vec3 r;
 if (length(horizontal)<0.0001) {
  r=normalize(vec3(INV_VIEW_MATRIX[0].x,0.0,INV_VIEW_MATRIX[0].z));
  horizontal=normalize(cross(r,vec3(0.0,1.0,0.0)));
 } else {
  horizontal=normalize(horizontal);
  r=normalize(cross(vec3(0.0,1.0,0.0),horizontal));
 }
 if (f.y<0.0) { f=horizontal; }
 vec3 u=normalize(cross(f,r));
 float yaw=atan(dot(horizontal,normalize(MODEL_MATRIX[0].xyz)),dot(horizontal,normalize(MODEL_MATRIX[2].xyz)));
 source_yaw=mod(yaw+6.28318530718,6.28318530718)/1.57079632679;
 source_elevation=clamp(asin(clamp(f.y,0.0,1.0))/0.78539816339,0.0,2.0);
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(r*h,0.0),vec4(u*h,0.0),vec4(f*h,0.0),vec4(pivot,1.0));
}
vec4 atlas(vec2 coord,float y,float e) {
 vec2 uv=clamp(coord,vec2(0.005),vec2(0.995));
 vec4 c=texture(source_atlas,vec2((uv.x+mod(y,4.0))*0.25,(uv.y+clamp(e,0.0,2.0))/3.0));
 return vec4(c.rgb*c.a,c.a);
}
void fragment() {
 float y0=floor(source_yaw);
 float e0=floor(source_elevation);
 vec4 a=mix(atlas(UV,y0,e0),atlas(UV,y0+1.0,e0),fract(source_yaw));
 vec4 b=mix(atlas(UV,y0,e0+1.0),atlas(UV,y0+1.0,e0+1.0),fract(source_yaw));
 vec4 tex=mix(a,b,fract(source_elevation));
 ALBEDO=tex.rgb/max(0.0001,tex.a);
 ALPHA=tex.a;ALPHA_SCISSOR_THRESHOLD=0.39;
 ROUGHNESS=0.96;
 // Approximate distant leaf distribution with neutral upward response,
 // never bake the current sun or exposure into the source atlas.
 NORMAL=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
}
