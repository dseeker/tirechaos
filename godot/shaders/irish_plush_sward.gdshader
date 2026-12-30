shader_type spatial;
render_mode cull_disabled,world_vertex_coords,diffuse_lambert,specular_disabled;
// Source CC0 Grass Medium 01 original color atlas. The two tiny green
// opaque strips were measured within the actual 1024px source image.
// Geometry defines the leaf outline; no whole-tuft alpha-card sampling.
uniform sampler2D leaf_source:source_color,repeat_disable,filter_linear;
uniform vec3 sward_eye=vec3(0.);
uniform float sward_clock=0.;
#include "res://shaders/open_grass_contact_lookup.gdshaderinc"
varying float blade_t;
varying float leaf_hue;
varying float pressed;
varying float source_selector;
void vertex(){
 vec3 root=MODEL_MATRIX[3].xyz;
 float t=UV.y;
 blade_t=t;
 leaf_hue=INSTANCE_CUSTOM.r;
 source_selector=INSTANCE_CUSTOM.g;
 float d=distance(root.xz,sward_eye.xz);
 float remaining=1.-smoothstep(5.5,8.5,d);
 float alive=smoothstep(INSTANCE_CUSTOM.b*.58,INSTANCE_CUSTOM.b*.58+.42,remaining);
 float yaw=INSTANCE_CUSTOM.a*TAU;
 vec3 side=vec3(cos(yaw),0.,sin(yaw));
 vec3 front=vec3(-side.z,0.,side.x);
 float h=mix(.072,.17,INSTANCE_CUSTOM.g)*alive;
 float width=mix(.011,.026,leaf_hue)*alive;
 float wind=sin(root.x*.82+root.z*.47-sward_clock*2.7)+.38*sin(root.z*1.61+sward_clock*4.2);
 vec3 tr=trodden(root.xz);
 pressed=clamp(tr.z,0.,1.);
 vec2 natural=front.xz*(.40+.45*INSTANCE_CUSTOM.a)+vec2(.8,.3)*wind*.12;
 vec2 bend=mix(natural,tr.xy*1.05,pressed);
 vec3 v=root;
 v.xz+=bend*h*t*t;
 v.y+=h*(t-.36*t*t*t)*(1.-.86*pressed);
 float shape=mix(.42,1.,smoothstep(0.,.32,t))*(1.-smoothstep(.48,1.,t));
 float twist=(INSTANCE_CUSTOM.g-.5)*t*.55;
 vec3 twisted=side*cos(twist)+front*sin(twist);
 v+=twisted*(UV.x*2.-1.)*width*.5*shape;
 VERTEX=v;
 NORMAL=normalize(vec3(0.,1.,0.)*.65+front*.55+twisted*(UV.x-.5)*.8);
}
void fragment(){
 // Sample only the verified original source photo strip, LOD0 prevents
 // sparse neighbouring UV islands bleeding into these narrow leaf texels.
 vec2 u1=vec2(mix(873.5,877.5,UV.x),mix(433.5,322.5,blade_t))/1024.;
 vec2 u2=vec2(mix(771.5,775.5,UV.x),mix(454.5,393.5,blade_t))/1024.;
 vec3 photo=textureLod(leaf_source,source_selector>.5?u1:u2,0.).rgb;
 ALBEDO=photo*mix(.68,1.30,smoothstep(0.,.85,blade_t))*mix(.90,1.1,leaf_hue);
 AO=mix(.45,1.,smoothstep(0.,.68,blade_t));
 AO_LIGHT_AFFECT=.7;
 BACKLIGHT=ALBEDO*.38*smoothstep(.15,.85,blade_t)*(1.-.32*pressed);
 ROUGHNESS=.86;
 if(!FRONT_FACING)NORMAL=-NORMAL;
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,.52));
}
