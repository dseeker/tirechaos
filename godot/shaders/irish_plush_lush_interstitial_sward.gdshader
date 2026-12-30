shader_type spatial;
render_mode cull_disabled,world_vertex_coords,diffuse_burley,alpha_to_coverage;
// Genuine photometric stereo leaf colour/opacity/normal/roughness/scatter.
// Source longitudinal x and transverse y follow the measured silhouette.
uniform sampler2D leaf_source:source_color,repeat_disable,filter_linear_mipmap;
uniform sampler2D leaf_opacity:repeat_disable,filter_linear_mipmap;
uniform sampler2D leaf_normal:hint_normal,repeat_disable,filter_linear_mipmap;
uniform sampler2D leaf_roughness:repeat_disable,filter_linear_mipmap;
uniform sampler2D leaf_scattering:source_color,repeat_disable,filter_linear_mipmap;
uniform vec3 sward_eye=vec3(0.);
uniform float sward_clock=0.;
#include "res://shaders/open_grass_contact_lookup.gdshaderinc"
#include "res://shaders/irish_lush_leaf_profile.gdshaderinc"
varying float blade_t;
varying float leaf_hue;
varying float pressed;
varying float source_leaf_id;
float leaf_hash(vec2 p){
 vec3 q=fract(vec3(p.xyx)*.1031);
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
void vertex(){
 vec3 root=MODEL_MATRIX[3].xyz;
 float t=UV.x;
 int leaf=clamp(int(UV2.x+.5),0,2);
 blade_t=t;
 float seed=leaf_hash(root.xz+float(leaf)*127.31);
 leaf_hue=leaf_hash(root.xz+float(leaf)*61.18);
 int variant=clamp(int(floor(fract(INSTANCE_CUSTOM.g+float(leaf)*.381966)*3.0)),0,2);
 vec3 photo=lush_leaf_profile(variant,t);
 float span=max(1.,lush_leaf_span(variant));
 source_leaf_id=float(variant);
 float d=distance(root.xz,sward_eye.xz);
 // Supplemental world roots disappear before the existing base layer.
 float remaining=1.-smoothstep(1.6,4.8,d);
 float alive=smoothstep(INSTANCE_CUSTOM.b*.50,INSTANCE_CUSTOM.b*.50+.50,remaining);
 float yaw=INSTANCE_CUSTOM.a*TAU+float(leaf)*2.399963+(seed-.5)*.54;
 vec3 side=vec3(cos(yaw),0.,sin(yaw));
 vec3 front=vec3(-side.z,0.,side.x);
 // Source photographed leaf linear dimension 6cm. A varied upright
 // short pasture crown retains green individual blades and curved tips.
 float length_m=mix(.035,.085,seed)*alive;
 float width=length_m*(2.*photo.z/span)*mix(.92,1.26,leaf_hue);
 // True source silhouette goes to a fine end. A zero-width final tip
 // keeps geometry continuous instead of rectangular quads.
 width*=1.-smoothstep(.88,1.,t);
 float wind=sin(root.x*.82+root.z*.47-sward_clock*2.7)+.38*sin(root.z*1.61+sward_clock*4.2);
 vec3 tr=trodden(root.xz);
 pressed=clamp(tr.z,0.,1.);
 vec2 natural=front.xz*mix(.36,.86,leaf_hue)+vec2(.8,.3)*wind*.11;
 vec2 bend=mix(natural,tr.xy*1.10,pressed);
 float upright=mix(.78,1.02,seed);
 float arch=mix(.21,.40,leaf_hue);
 float source_curve=(photo.y-lush_leaf_knot(variant,0).y)/span;
 vec3 v=root;
 v.xz+=bend*length_m*(.16*t+.84*t*t)+side.xz*source_curve*length_m;
 v.y+=length_m*(upright*t-arch*t*t*t)*(1.-.88*pressed);
 float twist=(seed-.5)*t*.55;
 vec3 twisted=side*cos(twist)+front*sin(twist);
 v+=twisted*(UV.y*2.-1.)*width*.5;
 VERTEX=v;
 vec3 grow=normalize(vec3(bend.x*(.16+1.68*t),(upright-3.*arch*t*t)*(1.-.88*pressed),bend.y*(.16+1.68*t)));
 TANGENT=grow;
 BINORMAL=normalize(twisted-grow*dot(grow,twisted));
 NORMAL=normalize(cross(TANGENT,BINORMAL));
}
void fragment(){
 vec3 profile=lush_leaf_profile(clamp(int(source_leaf_id+.5),0,2),UV.x);
 vec2 actual_leaf_uv=vec2(profile.x+.5,profile.y+.5+(UV.y*2.-1.)*profile.z)/1024.;
 vec4 photo=vec4(texture(leaf_source,actual_leaf_uv).rgb,texture(leaf_opacity,actual_leaf_uv).r);
 ALPHA=photo.a;ALPHA_SCISSOR_THRESHOLD=.42;ALPHA_ANTIALIASING_EDGE=.24;ALPHA_TEXTURE_COORDINATE=actual_leaf_uv*1024.;
 // Actual un-recoloured leaf reflectance. Ground source provides darkness
 // beneath crown gaps; don't exaggerate pale photographed root fringe.
 ALBEDO=photo.rgb*mix(.70,1.0,smoothstep(0.,.70,blade_t))*mix(.92,1.08,leaf_hue);
 ROUGHNESS=clamp(texture(leaf_roughness,actual_leaf_uv).r,.08,1.0);
 // Retain provider default dielectric specular; no synthetic gloss.
 AO=mix(.55,1.,smoothstep(0.,.65,blade_t));AO_LIGHT_AFFECT=.7;
 BACKLIGHT=texture(leaf_scattering,actual_leaf_uv).rgb*.25*smoothstep(.12,.80,blade_t)*(1.-.32*pressed);
 if(!FRONT_FACING){NORMAL=-NORMAL;BINORMAL=-BINORMAL;}
 NORMAL_MAP=texture(leaf_normal,actual_leaf_uv).rgb;NORMAL_MAP_DEPTH=.65;
}
