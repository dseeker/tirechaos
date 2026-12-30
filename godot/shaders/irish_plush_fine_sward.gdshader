shader_type spatial;
render_mode cull_disabled,world_vertex_coords,diffuse_lambert,specular_disabled;
// Actual existing CC0 Grass Medium 02 atlas, three isolated green leaf
// bodies. Original source strip checked opaque across every sampled texel.
uniform sampler2D leaf_source:source_color,repeat_disable,filter_linear;
uniform vec3 sward_eye=vec3(0.);
uniform float sward_clock=0.;
#include "res://shaders/open_grass_contact_lookup.gdshaderinc"
varying float blade_t;
varying float hue;
varying float pressed;
varying float source_selector;
float leaf_hash(vec2 p){
 vec3 q=fract(vec3(p.xyx)*.1031);
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
void vertex(){
 vec3 root=MODEL_MATRIX[3].xyz;
 float t=UV.y;
 float leaf=UV2.x;
 blade_t=t;
 float seed=leaf_hash(root.xz+leaf*127.31);
 hue=leaf_hash(root.xz+leaf*61.18);
 source_selector=fract(INSTANCE_CUSTOM.g+leaf*.381966);
 // Same world root identity as original, with much broader continuous
 // long-distance rolloff and staggered per-root coverage. Fade rank
 // independent of leaf choice; individual crowns never swap by camera.
 float d=distance(root.xz,sward_eye.xz);
 float remaining=1.-smoothstep(3.4,12.5,d);
 float alive=smoothstep(INSTANCE_CUSTOM.b*.50,INSTANCE_CUSTOM.b*.50+.50,remaining);
 float yaw=INSTANCE_CUSTOM.a*TAU+leaf*2.399963+(seed-.5)*.54;
 vec3 side=vec3(cos(yaw),0.,sin(yaw));
 vec3 front=vec3(-side.z,0.,side.x);
 float h=mix(.025,.069,seed)*alive;
 float spread=mix(.054,.115,hue)*alive;
 float width=mix(.0043,.0095,source_selector)*alive;
 float wind=sin(root.x*.82+root.z*.47-sward_clock*2.7)+.38*sin(root.z*1.61+sward_clock*4.2);
 vec3 tr=trodden(root.xz);
 pressed=clamp(tr.z,0.,1.);
 vec2 natural=front.xz+vec2(.8,.3)*wind*.11;
 vec2 bend=mix(natural,tr.xy*1.18,pressed);
 vec3 v=root;
 v.xz+=bend*spread*(.18*t+.82*t*t);
 // A low, spreading leaf arches and descends near the tip, creating a
 // layered silhouette rather than upright broad seedlings.
 v.y+=h*(sin(t*1.70)-.40*t*t*t)*(1.-.88*pressed);
 float shape=mix(.40,1.,smoothstep(0.,.24,t))*(1.-smoothstep(.54,1.,t));
 float twist=(seed-.5)*t*.65;
 vec3 twisted=side*cos(twist)+front*sin(twist);
 v+=twisted*(UV.x*2.-1.)*width*.5*shape;
 VERTEX=v;
 NORMAL=normalize(vec3(0.,1.,0.)*.83+front*.33+twisted*(UV.x-.5)*.72);
}
void fragment(){
 vec2 u1=vec2(mix(938.5,942.5,UV.x),mix(851.5,346.5,blade_t))/1024.;
 vec2 u2=vec2(mix(391.5,395.5,UV.x),mix(692.5,451.5,blade_t))/1024.;
 vec2 u3=vec2(mix(159.5,163.5,UV.x),mix(759.5,481.5,blade_t))/1024.;
 vec2 uv=source_selector<.33333?u1:(source_selector<.66667?u2:u3);
 vec3 photo=textureLod(leaf_source,uv,0.).rgb;
 ALBEDO=photo*mix(.58,1.05,smoothstep(0.,.75,blade_t))*mix(.89,1.08,hue);
 AO=mix(.48,1.,smoothstep(0.,.60,blade_t));AO_LIGHT_AFFECT=.7;
 BACKLIGHT=ALBEDO*.32*smoothstep(.15,.80,blade_t)*(1.-.32*pressed);
 ROUGHNESS=.86;
 if(!FRONT_FACING)NORMAL=-NORMAL;
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,.58));
}
