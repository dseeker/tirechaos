shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx,cull_disabled;
uniform sampler2D ocean_source_mask:filter_nearest,repeat_disable;
uniform vec2 source_origin_xz=vec2(-30230.,-20070.);
uniform vec2 source_size=vec2(926.,806.);
uniform float source_step=40.;
uniform float sea_level=-42.700755;
varying vec3 world_p;
float visual_curvature(vec2 xz){
 float r=length(xz);
 return r*r/12742000.*smoothstep(500.,2000.,r);
}
void vertex(){
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 VERTEX.y=sea_level-visual_curvature(wp.xz);
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
// Nonperiodic deterministic phase packets: independent incommensurate
// directions/wavelengths, broad spatial phase variation, pixel band-limits.
float hash21(vec2 a){return fract(sin(dot(a,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 a){
 vec2 i=floor(a),f=fract(a);f=f*f*(3.-2.*f);
 return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),f.x),mix(hash21(i+vec2(0.,1.)),hash21(i+vec2(1.,1.)),f.x),f.y);
}
void fragment(){
 vec2 sample_uv=((world_p.xz-source_origin_xz)/source_step+vec2(.5))/source_size;
 vec3 mask=texture(ocean_source_mask,sample_uv).rgb;
 if(mask.g<.5||mask.r<.5){discard;}
 vec2 q=world_p.xz;
 float px=max(length(dFdx(q)),length(dFdy(q)));
 vec2 slope=vec2(0.);
 float missing=0.;
 // Authored optical slope only, not measured ocean waves. No single
 // dominant sinusoid or lattice pattern: directions and phase packets
 // vary, with unresolved frequencies absorbed into GGX roughness.
 for(int i=0;i<12;i++){
  float f=float(i);
  float aa=-.74+f*2.39996323;
  vec2 dir=vec2(cos(aa),sin(aa));
  float wavelength=5.1*pow(1.229,f);
  float weight=1.-smoothstep(wavelength*.15,wavelength*.5,px);
  float amp=.016+.007*hash21(vec2(f,8.17));
  float phase=dot(q,dir)*(6.2831853/wavelength)+TIME*sqrt(9.82*6.2831853/wavelength)+f*1.617;
  phase+=3.8*(noise2(q*(.21/wavelength)+vec2(f*7.31,f*13.7))-.5);
  slope+=dir*amp*cos(phase)*weight;
  missing+=amp*amp*(1.-weight*weight);
 }
 slope-=q/6371000.;
 vec3 wn=normalize(vec3(-slope.x,1.,-slope.y));
 NORMAL=normalize((VIEW_MATRIX*vec4(wn,0.)).xyz);
 // Same dark absorbing dielectric color and approximate .02 Fresnel F0.
 // Broad, subtle unresolved wave roughness replaces visible grid stripes.
 ALBEDO=vec3(.006,.018,.024);
 SPECULAR=.25;
 ROUGHNESS=clamp(.19+sqrt(missing)*1.6,.19,.31);
 METALLIC=0.;
}
