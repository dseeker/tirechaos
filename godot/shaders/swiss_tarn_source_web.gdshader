shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// Reflected panorama and real generated bathymetry in WebGL; no screen-space
// ray March, no depth reconstruction dependency. Physical water/skip logic is
// unchanged. Ripples originate from actual recorded contact events.
uniform sampler2D sky_panorama : source_color, filter_linear, repeat_enable;
uniform sampler2D bed_depth : filter_linear, repeat_disable;
uniform sampler2D signed_shore : filter_linear, repeat_disable;
uniform bool soft_source_shore=false;
uniform vec2 tarn_center;
uniform vec2 tarn_radii;
uniform float water_level=0.0;
uniform float lake_clock=0.0;
uniform float sky_energy=.82;
uniform vec3 sun_direction=vec3(0,1,0);
uniform int impact_count=0;
uniform vec4 impacts[8];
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
 float shore=length(rel)/(1.0+.07*sin(ang*3.0+water_level*.041)+.04*cos(ang*5.0-.8));
 float shoreline=soft_source_shore?(texture(signed_shore,UV).r*2.0-1.0):bed;
 if(shore>1.025||shoreline<=.005){discard;}
 float wave=sin(p.x*.80+p.y*.33+lake_clock*1.7)+sin(p.y*1.2-p.x*.30-lake_clock*1.3);
 vec3 n=normalize(vec3(.028*wave,1.0,.035*cos(p.x+lake_clock*1.2)));
 float rim=smoothstep(.91,1.012,shore);
 float foam=(1.0-smoothstep(.025,.075,bed))*rim*smoothstep(.65,.84,noise(p*15.0+vec2(lake_clock*.06,-lake_clock*.04)))*.11;
 for(int i=0;i<8;i++){
  if(i>=impact_count){break;}
  float age=lake_clock-impacts[i].z;
  float d=length(p-impacts[i].xy);
  if(age<0.0||age>4.0)continue;
  float r=d-age*2.55;float width=.045+age*.07;
  float ring=exp(-pow(r/width,2.0))*exp(-age*.95)*impacts[i].w;
  float wake=exp(-pow((r+.14)/(.055+age*.08),2.0))*exp(-age*1.35)*impacts[i].w;
  foam+=ring*.23+wake*.065;
  n.xz+=normalize(p-impacts[i].xy+vec2(.001))*(sin(r*31.0)*ring*.15+sin((r+.14)*23.0)*wake*.068);
 }
 vec3 eye_world=normalize(CAMERA_POSITION_WORLD-wp);
 vec3 refl=reflect(-eye_world,normalize(n));
 vec2 uv_sky=vec2(atan(refl.x,-refl.z)/(2.0*PI)+.5,acos(clamp(refl.y,-1.0,1.0))/PI);
 vec3 sky=texture(sky_panorama,uv_sky).rgb;
 float peak=max(max(sky.r,sky.g),sky.b);
 sky*=min(1.0,2.8/max(.001,peak));
 sky=sky/(1.0+dot(sky,vec3(.2126,.7152,.0722)))*1.65;
 float f=.04+.96*pow(1.0-max(dot(eye_world,n),0.0),5.0);
 vec3 bed_col=mix(vec3(.24,.38,.42),vec3(.025,.16,.22),clamp(bed*.7,0.0,1.0));
 vec3 water=mix(bed_col,sky*sky_energy,clamp(f+.17,0.0,.85));
 water+=vec3(.65,.56,.40)*pow(max(dot(refl,normalize(sun_direction)),0.0),70.0)*.35;
 ALBEDO=mix(water,vec3(.44,.55,.59),clamp(foam,0.0,.34));
 float edge=soft_source_shore?(.24*smoothstep(.005,.040,shoreline)+.76*smoothstep(.014,.093,shoreline)):smoothstep(.005,.04,bed);
 ALPHA=edge*(1.0-smoothstep(1.0,1.025,shore));
}
