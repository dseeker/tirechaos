shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Exact clipped terrain triangles define the only surface. No procedural
// shoreline or displaced collision, and no inferred measured water depth.
uniform float lake_clock=0.0;
uniform int impact_count=0;
uniform vec4 impacts[8];
varying vec3 world_p;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 p=world_p.xz;
 vec2 slope=.014*vec2(cos(dot(p,vec2(2.1,1.4))-lake_clock*1.6),sin(dot(p,vec2(-1.7,3.8))+lake_clock*1.2));
 float foam=0.0;
 for(int i=0;i<8;i++){
  if(i>=impact_count)break;
  vec2 rel=p-impacts[i].xy;float age=max(0.0,lake_clock-impacts[i].z);float r=length(rel);
  float wave=exp(-pow((r-age*2.9)/(.25+age*.48),2.0))*exp(-age*1.3)*impacts[i].w;
  slope+=normalize(rel+vec2(.0001))*sin((r-age*2.9)*14.0)*wave*.18;
  foam=max(foam,exp(-r*r/(.05+age*.1))*exp(-age*6.0)*impacts[i].w*.25);
 }
 NORMAL=normalize(NORMAL+vec3(slope.x,slope.y,0.0));
 ALBEDO=mix(vec3(.08,.15,.12),vec3(.75,.78,.70),foam);
 ROUGHNESS=.17; METALLIC=.05; SPECULAR=.6; ALPHA=.78;
}
