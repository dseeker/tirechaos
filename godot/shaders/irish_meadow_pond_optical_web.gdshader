shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// Held actual opaque screen refraction + real generated bathymetry.
// Compatibility depth uses the documented OpenGL NDC transform.
// Actual contact ripples and physical water/skip topology unchanged.
uniform sampler2D sky_panorama : source_color, filter_linear, repeat_enable;
uniform sampler2D bed_depth : filter_linear, repeat_disable;
uniform vec2 tarn_center;
uniform vec2 tarn_radii;
uniform float water_level=0.0;
uniform float lake_clock=0.0;
uniform bool meadow_water_art=false;
// CPU canonical mask is baked into actual bathymetry for natural-banks review.
uniform bool meadow_natural_banks=false;
uniform float sky_energy=.82;
uniform vec3 sun_direction=vec3(0,1,0);
uniform int impact_count=0;
uniform vec4 impacts[8];
#include "res://shaders/irish_meadow_water_optics.gdshaderinc"
#include "res://shaders/irish_meadow_water_turbidity.gdshaderinc"
varying vec3 wp;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){
 vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;}
void fragment(){
 vec2 p=wp.xz;
 float bed=max(0.0,texture(bed_depth,UV).r*2.0);
 vec2 rel=(p-tarn_center)/tarn_radii;
 float ang=atan(rel.y,rel.x);
 float shore=meadow_natural_banks?0.0:length(rel)/(1.0+.07*sin(ang*3.0+water_level*.041)+.04*cos(ang*5.0-.8));
 if(shore>1.025||bed<=.005){discard;}
 float wave=sin(p.x*.80+p.y*.33+lake_clock*1.7)+sin(p.y*1.2-p.x*.30-lake_clock*1.3);
 vec3 n=normalize(vec3(.028*wave,1.0,.035*cos(p.x+lake_clock*1.2)));
 if(meadow_turbidity_review){vec2 s=meadow_wave_slope(p,lake_clock,false);n=normalize(vec3(s.x,1.,s.y));}
 float foam=(1.0-smoothstep(.035,.18,bed))*(meadow_water_art?.018:.40);
 for(int i=0;i<8;i++){
  if(i>=impact_count){break;}
  float age=lake_clock-impacts[i].z;
  float d=length(p-impacts[i].xy);
  float r=d-age*2.7;
  float ring=exp(-r*r*11.0)*exp(-max(age,0.0)*1.5);
  if(meadow_water_art){
   vec2 radial=p-impacts[i].xy;
   float az=atan(radial.y,radial.x);
   float rr=r+.034*sin(az*5.0+age*2.3)+.018*sin(az*9.0-age*1.7);
   float swell=exp(-rr*rr*11.0)*exp(-max(age,0.0)*1.5);
   float breakup=.85+.15*sin(p.x*7.1+p.y*5.7+age*2.);
   float aerated=exp(-d*d/((.16+age*.32)*(.16+age*.32)))*exp(-age*5.);
   foam+=aerated*.16+swell*max(0.0,sin(rr*14.))*breakup*.045*exp(-age*2.8);
   n.xz+=normalize(radial+vec2(.001))*sin(rr*14.)*swell*.19*breakup;
  }else{
   foam+=ring*.56;
   n.xz+=normalize(p-impacts[i].xy+vec2(.001))*ring*.13;
  }
 }
 vec3 eye_world=normalize(CAMERA_POSITION_WORLD-wp);
 vec3 refl=reflect(-eye_world,normalize(n));
 vec2 uv_sky=vec2(atan(refl.x,-refl.z)/(2.0*PI)+.5,acos(clamp(refl.y,-1.0,1.0))/PI);
 vec3 sky=texture(sky_panorama,uv_sky).rgb;
 sky=sky/(sky+vec3(1.0))*1.65;
 float f=.04+.96*pow(1.0-max(dot(eye_world,n),0.0),5.0);
 vec3 normal_w=normalize(n);
 float cos_theta=clamp(dot(eye_world,normal_w),0.,1.);
 float reflectance=.02037+.97963*pow(1.-cos_theta,5.);
 vec3 absorption=meadow_turbidity_review?MEADOW_POND_EXTINCTION:vec3(1.35,1.90,2.60);
 vec3 scatter=meadow_turbidity_review?MEADOW_POND_SCATTER:vec3(.030,.042,.022);
 #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 if(meadow_turbidity_review){absorption=MEADOW_COMPAT_POND_EXTINCTION;scatter=MEADOW_COMPAT_POND_SCATTER;}
 #endif
 vec4 underwater=meadow_actual_bed(SCREEN_UV,VERTEX,normal_w,bed,cos_theta,VIEW_MATRIX,INV_PROJECTION_MATRIX,INV_VIEW_MATRIX,absorption,scatter);
 vec3 water=mix(underwater.rgb,sky*sky_energy,reflectance);
 water+=vec3(.65,.56,.40)*pow(max(dot(refl,normalize(sun_direction)),0.),meadow_turbidity_review?52.:70.)*.12;
 float opacity=underwater.a>.5?1.0:meadow_fallback_opacity(bed,cos_theta,absorption,reflectance);
 if(underwater.a<.5)water/=max(opacity,.02);
 float foam_amount=clamp(foam,0.,.72);
 ALBEDO=meadow_linear_to_screen(mix(water,vec3(.68,.77,.78),foam_amount));
 ALPHA=smoothstep(.005,.04,bed)*(1.0-smoothstep(1.0,1.025,shore))*mix(opacity,1.0,foam_amount);
}
