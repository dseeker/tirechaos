shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Actual IGN survey photo-color once across source coordinates, not
// a calibrated PBR albedo. Original Dark Rock near cliff PBR analog
// is an independently licensed natural scan (NOT claimed basalt).
uniform sampler2D overview_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D rim_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D cones_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D flow_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform vec4 overview_rect;
uniform vec4 rim_rect;
uniform vec4 cones_rect;
uniform vec4 flow_rect;
uniform sampler2D continuous_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform vec4 continuous_rect;
uniform bool continuous_source=false;
uniform sampler2D dark_rock_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dark_rock_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dark_rock_rough:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dark_rock_ao:repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 dark_rock_mean=vec3(.12);
uniform vec4 heat_zones[4];
uniform bool physical_lights=true;
uniform bool distant_backdrop=false;
uniform float wind_clock=0.0;
varying vec3 world_p;
varying vec3 world_n;
const vec3 LUMA=vec3(.2126,.7152,.0722);
const float ROCK_WIDTH=2.4212;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
vec2 source_uv(vec2 p,vec4 rect){return clamp((p-rect.xy)/rect.zw,vec2(0.),vec2(1.));}
float source_weight(vec2 p,vec4 rect){
 vec2 a=p-rect.xy,b=rect.xy+rect.zw-p;
 return smoothstep(0.,16.,min(min(a.x,a.y),min(b.x,b.y)));
}
vec3 surveyed_color(vec2 p){
 vec3 color=texture(overview_photo,source_uv(p,overview_rect)).rgb;
 float r=source_weight(p,rim_rect),c=source_weight(p,cones_rect),f=source_weight(p,flow_rect);
 if(r>0.)color=mix(color,texture(rim_photo,source_uv(p,rim_rect)).rgb,r);
 if(c>0.)color=mix(color,texture(cones_photo,source_uv(p,cones_rect)).rgb,c);
 if(f>0.)color=mix(color,texture(flow_photo,source_uv(p,flow_rect)).rgb,f);
 if(continuous_source){float t=source_weight(p,continuous_rect);if(t>0.)color=mix(color,texture(continuous_photo,source_uv(p,continuous_rect)).rgb,t);}
 return color;
}
vec3 tri_weights(vec3 n){vec3 w=pow(abs(n),vec3(5));return w/max(.001,dot(w,vec3(1.)));}
vec3 tri_color(sampler2D tex,vec3 p,vec3 w){
 return texture(tex,p.zy/ROCK_WIDTH).rgb*w.x+texture(tex,p.xz/ROCK_WIDTH).rgb*w.y+texture(tex,p.xy/ROCK_WIDTH).rgb*w.z;
}
float tri_data(sampler2D tex,vec3 p,vec3 w){
 return texture(tex,p.zy/ROCK_WIDTH).r*w.x+texture(tex,p.xz/ROCK_WIDTH).r*w.y+texture(tex,p.xy/ROCK_WIDTH).r*w.z;
}
vec3 tri_detail_normal(vec3 p,vec3 w,vec3 n){
 vec3 nx=texture(dark_rock_normal,p.zy/ROCK_WIDTH).rgb*2.-1.;
 vec3 ny=texture(dark_rock_normal,p.xz/ROCK_WIDTH).rgb*2.-1.;
 vec3 nz=texture(dark_rock_normal,p.xy/ROCK_WIDTH).rgb*2.-1.;
 // Project source tangent perturbations onto the actual measured surface.
 vec3 d=vec3(0.,nx.y,nx.x)*w.x+vec3(ny.x,0.,ny.y)*w.y+vec3(nz.x,nz.y,0.)*w.z;
 return d-n*dot(d,n);
}
float heat_distance(vec2 p){
 float d=1000000.;
 for(int i=0;i<4;i++){vec4 z=heat_zones[i];vec2 q=(p-z.xy)/z.zw;d=min(d,(length(q)-1.)*min(z.z,z.w));}
 return d;
}
void fragment(){
 vec3 n=normalize(world_n);vec3 w=tri_weights(n);
 vec3 photo=surveyed_color(world_p.xz);
 vec2 outside=max(overview_rect.xy-world_p.xz,world_p.xz-overview_rect.xy-overview_rect.zw);
 float outside_m=length(max(outside,vec2(0.)));
 float near_field=(1.-smoothstep(10.,75.,length(VERTEX)))*(1.-smoothstep(4.,100.,outside_m));
 vec3 source_rock=tri_color(dark_rock_color,world_p,w);
 float measured_mean=max(.004,dot(dark_rock_mean,LUMA));
 float ratio=clamp(dot(source_rock,LUMA)/measured_mean,.45,1.65);
 // The photographed macro field stays in its own real colors. Local
 // genuine scan adds normalized relief shading/detail only at close range.
 vec3 base=photo*mix(1.,ratio,.48*near_field);
 float near_cliff=smoothstep(.27,.76,1.-abs(n.y))*(continuous_source?(1.-smoothstep(20.,180.,length(VERTEX))):near_field);
 vec3 cliff=source_rock*clamp(dot(photo,LUMA)/measured_mean,.2,2.);
 base=mix(base,cliff,.67*near_cliff);
 // Outside the declared source envelope never smear a photo edge to
 // kilometres: separate authored scenic continuation with actual generic scan.
 base=mix(base,source_rock*.62,smoothstep(12.,150.,outside_m));
 ALBEDO=max(base,vec3(0.));
 SPECULAR=.20;ROUGHNESS=mix(.92,clamp(tri_data(dark_rock_rough,world_p,w),.52,1.),near_field);
 if(!distant_backdrop && near_field>.001){
  NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(n+tri_detail_normal(world_p,w,n)*near_field*.8));
  AO=mix(1.,tri_data(dark_rock_ao,world_p,w),.48*near_field);
 }
 // Actual gameplay heat zone masks only; these are fictional authored
 // hazards, not an actual volcanic eruption shown by the archival imagery.
 float heat=heat_distance(world_p.xz);
 if(heat<0.){
  float inner=1.-smoothstep(-2.2,0.,heat);
  float ropy=continuous_source?clamp(dot(photo,LUMA)*3.2,.35,.85):(.55+.45*sin(world_p.x*.85+world_p.z*.42+sin(world_p.z*.38+wind_clock*.5)*1.8));
  ALBEDO=mix(ALBEDO,vec3(.075,.019,.009),.75);
  ROUGHNESS=.64;
  EMISSION=vec3(1.,.16,.025)*inner*(.45+.55*ropy)*(physical_lights?8500.:2.8);
 }
}
