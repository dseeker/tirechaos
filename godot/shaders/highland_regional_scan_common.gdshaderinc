// Actual Poly Haven CC0 photographic PBR scans. Independent material proxies, not local aerial imagery.
uniform sampler2D habitat_weights:filter_linear_mipmap,repeat_disable;
uniform sampler2D plant_likelihood:filter_linear_mipmap,repeat_disable;
uniform sampler2D geom_exposure:filter_linear_mipmap,repeat_disable;
uniform sampler2D survey_light_normals:filter_linear_mipmap,repeat_disable;
uniform sampler2DArray scan_diff:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2DArray scan_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2DArray scan_arm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec2 source_min;
uniform vec2 source_span=vec2(2980.);
uniform vec2 source_size=vec2(597.);
uniform bool distant_backdrop=false;
varying vec3 world_p;
varying vec3 world_n;
vec2 source_uv(vec2 p){return (clamp((p-source_min)/source_span,0.,1.)*(source_size-1.)+.5)/source_size;}
vec4 source_weights(vec3 p){vec4 w=texture(habitat_weights,source_uv(p.xz));return w/max(dot(w,vec4(1)),.001);}
vec3 source_legacy_normal(vec3 p,vec3 n,float dist){vec3 q=normalize(texture(survey_light_normals,source_uv(p.xz)).xyz*2.-1.);return normalize(mix(normalize(n),q,smoothstep(18.,125.,dist)));}
float scan_hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float scan_noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(scan_hash(i),scan_hash(i+vec2(1,0)),f.x),mix(scan_hash(i+vec2(0,1)),scan_hash(i+vec2(1,1)),f.x),f.y);}
void scan_projection(vec2 q,float layer,float metric,vec3 u_axis,vec3 v_axis,out vec3 albedo,out vec3 arm,out vec3 perturb){
 vec3 uv=vec3(q/metric,layer);albedo=texture(scan_diff,uv).rgb;arm=texture(scan_arm,uv).rgb;
 vec3 n=texture(scan_normal,uv).rgb*2.-1.;perturb=(u_axis*n.x-v_axis*n.y)/max(n.z,.25);
}
void scan_terrain(vec3 p,vec3 n,float layer,float metric,out vec3 col,out vec3 arm,out vec3 perturb){
 vec3 t=pow(abs(n),vec3(5));t/=max(dot(t,vec3(1)),.0001);
 vec3 cx,cy,cz,ax,ay,az,px,py,pz;
 scan_projection(p.zy,layer,metric,vec3(0,0,1),vec3(0,1,0),cx,ax,px);
 scan_projection(p.xz,layer,metric,vec3(1,0,0),vec3(0,0,1),cy,ay,py);
 scan_projection(p.xy,layer,metric,vec3(1,0,0),vec3(0,1,0),cz,az,pz);
 col=t.x*cx+t.y*cy+t.z*cz;arm=t.x*ax+t.y*ay+t.z*az;perturb=t.x*px+t.y*py+t.z*pz;
}
void scan_ground(vec3 p,float layer,float metric,out vec3 col,out vec3 arm,out vec3 perturb){scan_projection(p.xz,layer,metric,vec3(1,0,0),vec3(0,0,1),col,arm,perturb);}
void scan_palette(vec3 p,vec3 n,vec4 w,vec4 e,float footprint,out vec3 col,out vec3 arm,out vec3 perturb){
 vec3 c0,c1,c2,c3,c4,c5,c6,c7,a0,a1,a2,a3,a4,a5,a6,a7,d0,d1,d2,d3,d4,d5,d6,d7;
 // Provider spans: grass 2.51m, heath 2m, mud 1.3m, mossy rock 3m, scree 3m.
 // Wide photographic sources: grass/rock 15m; fracture slabs 50m; broken dark rock 80m.
 scan_ground(p,0.,2.51,c0,a0,d0);scan_ground(p,1.,2.,c1,a1,d1);scan_ground(p,2.,1.3,c2,a2,d2);
 scan_terrain(p,n,3.,3.,c3,a3,d3);scan_terrain(p,n,4.,3.,c4,a4,d4);
 scan_ground(p,5.,15.,c5,a5,d5);scan_terrain(p,n,6.,50.,c6,a6,d6);scan_terrain(p,n,7.,80.,c7,a7,d7);
 float g=smoothstep(.018,.19,footprint),r=smoothstep(.035,.38,footprint),talus=clamp(e.g*(1.-e.r),0.,1.);
 col=w.x*mix(c0,c5,g)+w.y*mix(c1,c5,g*.6)+w.z*c2+w.w*mix(mix(c3,c4,talus),mix(c6,c7,talus),r);
 arm=w.x*mix(a0,a5,g)+w.y*mix(a1,a5,g*.6)+w.z*a2+w.w*mix(mix(a3,a4,talus),mix(a6,a7,talus),r);
 perturb=w.x*mix(d0,d5,g)+w.y*mix(d1,d5,g*.6)+w.z*d2+w.w*mix(mix(d3,d4,talus),mix(d6,d7,talus),r);
 perturb-=n*dot(n,perturb);perturb*=1.-smoothstep(.20,1.8,footprint);
}
