shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, shadows_disabled;
// Opaque open-water surface (unknown bathymetry). Godot dielectric BRDF uses
// the existing actual environment sky, physical sun and camera exposure.
// Independent travelling wave directions do not tile a painted lake texture.
uniform float lake_clock=0.0;
uniform int impact_count=0;
uniform vec4 impacts[8];
varying vec3 world_p;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 p=world_p.xz;float t=lake_clock;
 vec2 slope=.034*cos(dot(p,vec2(.91,1.76))-t*1.35)*vec2(.46,.89);
 slope+=.021*cos(dot(p,vec2(4.31,-2.62))+t*2.7)*vec2(.86,-.52);
 slope+=.009*cos(dot(p,vec2(-13.27,8.44))-t*5.2)*vec2(-.84,.54);
 float wake=0.;
 for(int i=0;i<8;i++){
  if(i>=impact_count)break;
  vec4 hit=impacts[i];float age=t-hit.z;vec2 q=p-hit.xy;float r=length(q);
  float env=exp(-pow((r-age*2.9)/(.25+age*.5),2.))*exp(-age*.90)*hit.w;
  slope+=normalize(q+vec2(.0001))*sin((r-age*2.9)*14.)*env*.26;
  wake=max(wake,env*(.42+.58*sin(r*18.-age*7.))*exp(-age*.45));
 }
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(-slope.x,1.,-slope.y)),0.)).xyz);
 // Approximate open-water absorption colour; not a measured optical property.
 ALBEDO=mix(vec3(.021,.045,.055),vec3(.39,.48,.49),clamp(wake*.46,0.,.6));
 ROUGHNESS=mix(.12,.36,clamp(wake,0.,1.));
 METALLIC=0.;SPECULAR=.5;
}
