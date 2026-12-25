shader_type spatial;
render_mode cull_back;
uniform sampler2D rock_color : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool physical_units=false;
uniform vec3 tire_world=vec3(-10000.);
uniform float tire_clearance=.52;
uniform float lava_clock=0.;
varying vec3 world_p;
varying float crust_height;
#include "res://shaders/caldera_lava_art.gdshaderinc"
// Verbatim authoritative radial mask from both terrain shader paths.
float radial_delta(float a,float b){return atan(sin(a-b),cos(a-b));}
float radial_caldera_distance(vec2 p){
 vec2 v=p-vec2(50.0,0.0);float r=length(v),a=atan(v.y,v.x),d=1000000.0;
 float feeders[3]=float[3](.68,2.25,-1.62);float widths[3]=float[3](3.0,3.8,2.7);
 float fissures[3]=float[3](340.0,850.0,1370.0);float fw[3]=float[3](2.6,2.4,3.1);
 for(int i=0;i<3;i++){
  if(r>65.0&&r<1590.0){
   float angle=feeders[i]+.13*sin(r*.006+float(i)*1.7);
   float delta=radial_delta(a,angle);
   if(abs(delta)<1.57079633){d=min(d,abs(delta)*r-widths[i]);}
  }
  float ridge=fissures[i]+27.0*sin(a*3.0+float(i)*1.2)+12.0*sin(a*7.0+float(i)*.4);
  float arc=max(0.0,.08-cos(a*2.0+float(i)*1.6))*r;
  d=min(d,max(abs(r-ridge)-fw[i],arc-.04));
 }
 d=min(d,(length((p-vec2(50.0,0.0))/vec2(24.0,22.0))-1.0)*22.0);
 d=min(d,(length((p-vec2(-680.0,350.0))/vec2(33.0,43.0))-1.0)*33.0);
 d=min(d,(length((p-vec2(500.0,-700.0))/vec2(42.0,29.0))-1.0)*29.0);
 d=min(d,(length((p-vec2(920.0,520.0))/vec2(45.0,33.0))-1.0)*33.0);
 d=min(d,(length((p-vec2(-1190.0,-620.0))/vec2(38.0,27.0))-1.0)*27.0);
 return d;
}
void vertex(){
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float distance_to_tire=length(wp.xz-tire_world.xz);
 float clearance=smoothstep(tire_clearance+.10,tire_clearance+1.0,distance_to_tire);
 crust_height=UV2.x;
 float liquid=1.-smoothstep(.035,.13,crust_height);
 // Tiny travelling surface undulation. No surface displacement in the
 // underlying physical mesh. Fade at mixed-LOD edges and tire footprint.
 float wave=(.011+.010*sin(wp.x*.77+wp.z*.59-lava_clock*2.1))*liquid*UV2.y;
 VERTEX.y-=(.025+crust_height)*(1.-clearance);
 VERTEX.y+=wave*clearance;
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
 vec2 p=world_p.xz;
 if(length(p-tire_world.xz)<tire_clearance+.07)discard;
 float footprint=max(length(dFdx(p)),length(dFdy(p)));
 // The indexed triangles are wholly inside the actual hazard SDF. Read
 // authored zone depth in the same shader field: mesh is a shallow cap.
 float sdf=radial_caldera_distance(p);
 if(sdf>=0.)discard;
 vec4 field=lava_ropy_field(p,sdf,lava_clock,footprint);
 float crust=smoothstep(.045,.15,crust_height);
 field.x*=mix(1.,.09,crust);
 vec2 q=lava_advected(p,lava_clock)/2.421;
 vec3 scan=texture(rock_color,q).rgb;
 vec3 stone=mix(scan*1.6,vec3(.043,.039,.037),.46)*mix(.85,1.22,crust);
 ALBEDO=mix(stone,vec3(.105,.022,.004),field.x*.9);
 // True mesh crown normals are the primary relief. Only restrained natural
 // scan detail, no artificial periodic zigzag bump or painted fold shading.
 NORMAL_MAP=texture(rock_normal,q).xyz;
 NORMAL_MAP_DEPTH=.27*(1.-field.x*.65);
 ROUGHNESS=mix(.81,.37,field.x);
 SPECULAR=.24;
 EMISSION=lava_liquid_skin(p,lava_clock,footprint,field)*(physical_units?1880.:1.);
}
