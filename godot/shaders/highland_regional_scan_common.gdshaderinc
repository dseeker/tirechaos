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
uniform bool source_ecotones=false;
// Optional real 10m multi-date surface-reflectance chromaticity data.
// This is linear confidence-premultiplied data, not a source-color texture.
uniform bool sentinel_chroma_enabled=false;
uniform sampler2D sentinel_chroma_map:filter_linear_mipmap,repeat_disable;
uniform vec4 sentinel_chroma_bounds;
uniform vec3 source_leaf_linear_rgb=vec3(.1290884,.1393510,.0568768);
varying vec3 world_p;
varying vec3 world_n;
vec2 source_uv(vec2 p){return (clamp((p-source_min)/source_span,0.,1.)*(source_size-1.)+.5)/source_size;}
vec4 source_weights(vec3 p){vec4 w=texture(habitat_weights,source_uv(p.xz));return w/max(dot(w,vec4(1)),.001);}
vec3 source_legacy_normal(vec3 p,vec3 n,float dist){vec3 q=normalize(texture(survey_light_normals,source_uv(p.xz)).xyz*2.-1.);return normalize(mix(normalize(n),q,smoothstep(18.,125.,dist)));}
float scan_hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float scan_noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(scan_hash(i),scan_hash(i+vec2(1,0)),f.x),mix(scan_hash(i+vec2(0,1)),scan_hash(i+vec2(1,1)),f.x),f.y);}
void scan_projection(vec2 q,float layer,float metric,vec3 u_axis,vec3 v_axis,out vec3 albedo,out vec3 arm,out vec3 perturb){
 vec2 uv0=q/metric;
 vec2 dx=dFdx(uv0),dy=dFdy(uv0);
 float stochastic_mix=!source_ecotones?0.:(layer>=5.?1.:smoothstep(.018,.075,max(length(dx),length(dy))));
 if(stochastic_mix<.00001){
  vec3 uv=vec3(uv0,layer);albedo=texture(scan_diff,uv).rgb;arm=texture(scan_arm,uv).rgb;
  vec3 n=texture(scan_normal,uv).rgb*2.-1.;perturb=(u_axis*n.x-v_axis*n.y)/max(n.z,.25);return;
 }
 // Same original physical metric scale, independently offset/quarter-turned
 // photographic macro patches. Four overlapping source samples with exact
 // transformed gradients and inverse tangent-normal rotations. No UV stretch.
 vec2 patch=uv0/.85,cell=floor(patch),f=smoothstep(vec2(.12),vec2(.88),fract(patch));
 albedo=vec3(0.);arm=vec3(0.);perturb=vec3(0.);
 for(int j=0;j<2;j++)for(int i=0;i<2;i++){
  vec2 k=cell+vec2(float(i),float(j));float weight=(i==0?1.-f.x:f.x)*(j==0?1.-f.y:f.y);
  if(weight<.00001)continue;
  float phase=floor(scan_hash(k+vec2(17.3,9.1))*4.)*1.570796327;
  mat2 rot=mat2(vec2(cos(phase),sin(phase)),vec2(-sin(phase),cos(phase)));
  vec2 offset=vec2(scan_hash(k+vec2(7.7,19.1)),scan_hash(k+vec2(9.3,47.5)));
  vec3 uv=vec3(rot*uv0+offset,layer);
  albedo+=textureGrad(scan_diff,uv,rot*dx,rot*dy).rgb*weight;
  arm+=textureGrad(scan_arm,uv,rot*dx,rot*dy).rgb*weight;
  vec3 n=textureGrad(scan_normal,uv,rot*dx,rot*dy).rgb*2.-1.;
  vec2 d=transpose(rot)*vec2(n.x,-n.y);
  perturb+=(u_axis*d.x+v_axis*d.y)*weight/max(n.z,.25);
 }
 if(stochastic_mix<.99999){
  // Fade the distant near-role anti-repetition in as projected texel size
  // grows. Preserve the actual unmixed original PBR up close.
  vec3 uv=vec3(uv0,layer);
  vec3 c=textureGrad(scan_diff,uv,dx,dy).rgb;
  vec3 a=textureGrad(scan_arm,uv,dx,dy).rgb;
  vec3 n=textureGrad(scan_normal,uv,dx,dy).rgb*2.-1.;
  vec3 d=(u_axis*n.x-v_axis*n.y)/max(n.z,.25);
  albedo=mix(c,albedo,stochastic_mix);arm=mix(a,arm,stochastic_mix);perturb=mix(d,perturb,stochastic_mix);
 }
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
vec3 source_macro_chroma(vec3 col,vec2 p,float footprint){
 if(!sentinel_chroma_enabled)return col;
 vec2 uv=(p-sentinel_chroma_bounds.xy)/(sentinel_chroma_bounds.zw-sentinel_chroma_bounds.xy);
 // Take derivatives before any per-fragment spatial rejection, to keep
 // the data mip footprint well defined at the measured crop edge.
 vec2 uv_dx=dFdx(uv),uv_dy=dFdy(uv);
 if(any(lessThan(p,sentinel_chroma_bounds.xy))||any(greaterThanEqual(p,sentinel_chroma_bounds.zw)))return col;
 vec4 data=textureGrad(sentinel_chroma_map,uv,uv_dx,uv_dy);
 // Zero confidence is original material; linear/mip filtering interpolates
 // premultiplied source confidence, not fabricated colored missing pixels.
 if(data.a<=.00392)return col;
 vec3 c=data.rgb*(1.5/data.a);vec3 l=vec3(.2126,.7152,.0722);
 float lum=dot(col,l);vec3 target=c*(lum/max(dot(c,l),.0001));
 // The calibrated source color is only a macro chroma guide. Keep actual
 // source scan luminance and independent PBR details; no shadow or
 // absolute satellite brightness is baked into the surface.
 vec2 edge=min(p-sentinel_chroma_bounds.xy,sentinel_chroma_bounds.zw-p);
 float weight=.72*data.a*smoothstep(.10,.65,footprint)*smoothstep(0.,60.,min(edge.x,edge.y));
 return mix(col,target,weight);
}
void scan_palette(vec3 p,vec3 n,vec4 w,vec4 e,vec4 plant,float footprint,out vec3 col,out vec3 arm,out vec3 perturb){
 vec3 c0,c1,c2,c3,c4,c5,c6,c7,a0,a1,a2,a3,a4,a5,a6,a7,d0,d1,d2,d3,d4,d5,d6,d7;
 // Provider spans: grass 2.51m, heath 2m, mud 1.3m, mossy rock 3m, scree 3m.
 // Wide photographic sources: grass/rock 15m; fracture slabs 50m; broken dark rock 80m.
 scan_ground(p,0.,2.51,c0,a0,d0);scan_ground(p,1.,2.,c1,a1,d1);scan_ground(p,2.,1.3,c2,a2,d2);
 scan_terrain(p,n,3.,3.,c3,a3,d3);scan_terrain(p,n,4.,3.,c4,a4,d4);
 scan_ground(p,5.,15.,c5,a5,d5);scan_terrain(p,n,6.,50.,c6,a6,d6);scan_terrain(p,n,7.,80.,c7,a7,d7);
 float g=smoothstep(.018,.19,footprint),r=smoothstep(.035,.38,footprint),talus=clamp(e.g*(1.-e.r),0.,1.);
 vec3 grass=mix(c0,c5,g);
 if(source_ecotones){
  // Subpixel vegetation cover approximation from actual original leaf median
  // and existing source-informed plant likelihood. Not a surveyed leaf colour,
  // abundance or image of this landscape. Existing macro luminance supplies
  // spatial variation; source role weights are unchanged in aggregate.
  float coverage=clamp(plant.g*.74*smoothstep(.55,.91,n.y),0.,.68)*smoothstep(.08,.38,footprint);
  float macro_luma=dot(c5,vec3(.2126,.7152,.0722));
  grass=mix(grass,source_leaf_linear_rgb*clamp(macro_luma/.1203154,.70,1.35),coverage);
 }
 col=w.x*grass+w.y*mix(c1,c5,g*.6)+w.z*c2+w.w*mix(mix(c3,c4,talus),mix(c6,c7,talus),r);
 arm=w.x*mix(a0,a5,g)+w.y*mix(a1,a5,g*.6)+w.z*a2+w.w*mix(mix(a3,a4,talus),mix(a6,a7,talus),r);
 perturb=w.x*mix(d0,d5,g)+w.y*mix(d1,d5,g*.6)+w.z*d2+w.w*mix(mix(d3,d4,talus),mix(d6,d7,talus),r);
 col=source_macro_chroma(col,p.xz,footprint);
 perturb-=n*dot(n,perturb);perturb*=1.-smoothstep(.20,1.8,footprint);
}
