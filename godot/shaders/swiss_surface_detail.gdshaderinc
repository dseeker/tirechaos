// Explicit native Swiss PBR lookdev, existing source-verified CC0 maps only.
// Paint local material detail without changing vertex positions or physics.
uniform bool swiss_surface_detail_enabled=false;
uniform bool swiss_genuine_rock_enabled=false;
uniform sampler2D swiss_weathered_snow_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D swiss_weathered_snow_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D swiss_weathered_snow_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D swiss_layered_rock_color_height:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D swiss_layered_rock_surface:repeat_enable,filter_linear_mipmap_anisotropic;
// Poly Haven source physical scan widths. Rock038's source width isn't
// documented, so 4.5m is explicitly an artistic scale analogue.
const float SWISS_POWDER_SPAN=2.0;
const float SWISS_WEATHERED_SPAN=2.0;
const float SWISS_MARBLE_SPAN=5.7;
const float SWISS_LAYERED_SPAN=4.5;
// Rock045 official physical source width. Relief depth below is artistic
// normalized height-field shading, not surveyed or physical displacement.
const float SWISS_GENUINE_ROCK_SPAN=2.4;
const float SWISS_MEADOW_SPAN=2.4;
struct SwissPBRPlane { vec3 color; vec2 slope; float roughness; float height; float ao; };

// Recover tangent slope from normalized GL normal XY, rather than treating
// encoded XY as a linear height derivative. Bound near-grazing extremes.
vec2 swiss_scan_slope(vec2 encoded){
 vec2 xy=encoded*2.0-1.0;
 xy*=min(1.0,.965/max(.001,length(xy)));
 float z=sqrt(max(.065,1.0-dot(xy,xy)));
 vec2 slope=xy/z;
 return slope*min(1.0,1.55/max(.001,length(slope)));
}
SwissPBRPlane swiss_pbr_projection(sampler2D color_map,sampler2D normal_map,sampler2D rough_map,vec2 p,vec2 dx,vec2 dy,float span,float blend,float far_m,float relief){
 mat2 r=swiss_rot();
 vec2 uv=p/span,du=dx/span,dv=dy/span;
 vec2 v=r*uv*.83+vec2(.31,.67),eu=r*du*.83,ev=r*dv*.83;
 float widen=1.0+2.0*far_m;
 vec3 col=mix(textureGrad(color_map,uv,du*widen,dv*widen).rgb,textureGrad(color_map,v,eu*widen,ev*widen).rgb,blend);
 // Area filtering attenuates fine color without erasing the intermediate
 // scale as aggressively as the former 45–210m all-map average.
 col=mix(col,textureLod(color_map,vec2(.5),16.0).rgb,far_m*.82);
 vec2 slope=vec2(0.0);
 float rough=textureLod(rough_map,vec2(.5),16.0).r;
 if(relief>.002){
  vec2 a=swiss_scan_slope(textureGrad(normal_map,uv,du,dv).xy);
  vec2 b=transpose(r)*swiss_scan_slope(textureGrad(normal_map,v,eu,ev).xy)*.83;
  slope=mix(a,b,blend);
  rough=mix(textureGrad(rough_map,uv,du,dv).r,textureGrad(rough_map,v,eu,ev).r,blend);
 }
 return SwissPBRPlane(col,slope,rough,.5,1.0);
}
// Near dominant plane only: bounded 6-sample ray through authenticated
// Rock045 height alpha, with the same two rotated UVs as the PBR input.
// This is virtual surface shading, never a changed mesh or collider.
float swiss_rock_relief_depth(vec2 uv,vec2 v,vec2 du,vec2 dv,vec2 eu,vec2 ev,vec2 travel,mat2 r,float blend){
 float prev_depth=0.0;
 float prev_delta=-(1.0-mix(textureGrad(swiss_layered_rock_color_height,uv,du,dv).a,textureGrad(swiss_layered_rock_color_height,v,eu,ev).a,blend));
 float result=1.0;
 for(int i=1;i<=6;i++){
  float depth=float(i)/6.0;
  vec2 shift=travel*depth;
  float h=mix(textureGrad(swiss_layered_rock_color_height,uv-shift,du,dv).a,
      textureGrad(swiss_layered_rock_color_height,v-r*shift*.83,eu,ev).a,blend);
  float delta=depth-(1.0-h);
  if(delta>=0.0){result=mix(prev_depth,depth,clamp(-prev_delta/max(.001,delta-prev_delta),0.0,1.0));break;}
  prev_depth=depth;prev_delta=delta;
 }
 return result;
}
SwissPBRPlane swiss_layer_projection(vec2 p,vec2 dx,vec2 dy,float blend,float far_m,float relief,vec2 view_tangent,float view_axis,float depth_strength){
 // Orient the existing oblique source seams toward broadly bedded cliff
 // material, not as a claim about actual geographic fracture positions.
 mat2 bed=mat2(vec2(.894,-.447),vec2(.447,.894));
 mat2 r=swiss_rot();
 float span=swiss_genuine_rock_enabled?SWISS_GENUINE_ROCK_SPAN:SWISS_LAYERED_SPAN;
 vec2 uv=bed*(p/span),du=bed*(dx/span),dv=bed*(dy/span);
 vec2 v=r*uv*.83+vec2(.27,.59),eu=r*du*.83,ev=r*dv*.83;
 if(swiss_genuine_rock_enabled && depth_strength>.005 && view_axis>.16){
  // Artistic relief scale capped to 0.045 UV, about 10.8 cm on this
  // documented 2.4m scan. Avoid grazing blow-up and distance shimmer.
  vec2 travel=bed*(view_tangent/max(.30,view_axis))*(.085/span)*depth_strength;
  travel*=min(1.0,.045/max(.001,length(travel)));
  float depth=swiss_rock_relief_depth(uv,v,du,dv,eu,ev,travel,r,blend);
  vec2 shift=travel*depth;uv-=shift;v-=r*shift*.83;
 }
 float widen=1.0+2.0*far_m;
 vec4 a=textureGrad(swiss_layered_rock_color_height,uv,du*widen,dv*widen);
 vec4 b=textureGrad(swiss_layered_rock_color_height,v,eu*widen,ev*widen);
 vec4 src=mix(a,b,blend);
 vec3 col=mix(src.rgb,textureLod(swiss_layered_rock_color_height,vec2(.5),16.0).rgb,far_m*.82);
 vec4 avg=textureLod(swiss_layered_rock_surface,vec2(.5),16.0);
 float rough=avg.b,ao=1.0;
 vec2 slope=vec2(0.0);
 if(relief>.002){
  vec4 sa=textureGrad(swiss_layered_rock_surface,uv,du,dv);
  vec4 sb=textureGrad(swiss_layered_rock_surface,v,eu,ev);
  vec2 slope_a=transpose(bed)*swiss_scan_slope(sa.rg);
  vec2 slope_b=transpose(bed)*transpose(r)*swiss_scan_slope(sb.rg)*.83;
  slope=mix(slope_a,slope_b,blend);
  rough=mix(sa.b,sb.b,blend);
  ao=mix(sa.a,sb.a,blend);
 }
 // Alpha is the existing measured normalized height map; it only
 // influences material blending, never the mesh silhouette or collision.
 return SwissPBRPlane(col,slope,rough,src.a,ao);
}
vec3 swiss_layer_macro(vec2 p,vec2 dx,vec2 dy,float blend){
 mat2 r=swiss_rot();
 vec2 q=p/34.0,v=r*p/49.0+vec2(.41,.19);
 return mix(textureGrad(swiss_layered_rock_color_height,q,dx/8.5,dy/8.5).rgb,
 textureGrad(swiss_layered_rock_color_height,v,r*dx/12.25,r*dy/12.25).rgb,blend);
}
vec3 swiss_alpine_cover(vec3 p,vec3 n,vec3 c){
 // Visual-only partition: avoid residual meadow between powder and
 // exposed rock at high altitude. Existing physical classifier is untouched.
 float high=smoothstep(2200.0,2550.0,p.y+1000.0);
 float transfer=c.z*high;
 float gentle=1.0-smoothstep(.15,.43,1.0-clamp(n.y,0.0,1.0));
 return vec3(c.x+transfer*gentle,c.y+transfer*(1.0-gentle),c.z-transfer);
}
void swiss_surface_detail(vec3 p,vec3 n,vec3 source_cover,vec3 dx,vec3 dy,vec3 view_world,float distance_m,float b,
 out vec3 color,out vec3 surface_normal,out float roughness,out float occlusion,out float specular){
 vec3 c=swiss_alpine_cover(p,n,source_cover);
 float far_m=smoothstep(55.0,285.0,distance_m);
 float relief=1.0-smoothstep(30.0,160.0,distance_m);
 float patch=swiss_noise(p.xz*.011+vec2(p.y*.002,-p.y*.003))*.62+swiss_noise(p.xz*.004)*.38;
 float sx=n.x>=0.0?1.0:-1.0,sy=n.y>=0.0?1.0:-1.0,sz=n.z>=0.0?1.0:-1.0;
 vec2 px=vec2(-sx*p.z,p.y),py=vec2(p.x,-sy*p.z),pz=vec2(sz*p.x,p.y);
 vec2 dx_x=vec2(-sx*dx.z,dx.y),dy_x=vec2(-sx*dy.z,dy.y);
 vec2 dx_y=vec2(dx.x,-sy*dx.z),dy_y=vec2(dy.x,-sy*dy.z);
 vec2 dx_z=vec2(sz*dx.x,dx.y),dy_z=vec2(sz*dy.x,dy.y);
 // Signed right-handed projection frames, same source UV/projection for
 // color, roughness and normal, including inverse secondary rotation.
 vec3 w=pow(abs(n),vec3(3.0));w/=max(.001,w.x+w.y+w.z);
 vec3 rock=vec3(.23),rock_slope=vec3(0.0);float rock_rough=.87,rock_ao=1.0;
 vec3 snow=vec3(.39),snow_slope=vec3(0.0);float snow_rough=.80;
 vec3 grass=vec3(.19),grass_slope=vec3(0.0);float grass_rough=.72;
 if(c.y>.012){
  SwissPBRPlane mx=swiss_pbr_projection(rock_albedo,rock_normal,rock_roughness,px,dx_x,dy_x,SWISS_MARBLE_SPAN,b,far_m,relief);
  SwissPBRPlane my=swiss_pbr_projection(rock_albedo,rock_normal,rock_roughness,py,dx_y,dy_y,SWISS_MARBLE_SPAN,b,far_m,relief);
  SwissPBRPlane mz=swiss_pbr_projection(rock_albedo,rock_normal,rock_roughness,pz,dx_z,dy_z,SWISS_MARBLE_SPAN,b,far_m,relief);
  float depth_strength=swiss_genuine_rock_enabled?smoothstep(.35,.68,c.y)*(1.0-smoothstep(12.0,36.0,distance_m)):0.0;
  // At most one dominant projection uses the near relief ray. Other
  // projections use the same genuine source but their original sampling.
  bool primary_x=w.x>=w.y && w.x>=w.z;
  bool primary_y=!primary_x && w.y>=w.z;
  bool primary_z=!primary_x && !primary_y;
  SwissPBRPlane lx=swiss_layer_projection(px,dx_x,dy_x,b,far_m,relief,vec2(-sx*view_world.z,view_world.y),sx*view_world.x,primary_x?depth_strength:0.0);
  SwissPBRPlane ly=swiss_layer_projection(py,dx_y,dy_y,b,far_m,relief,vec2(view_world.x,-sy*view_world.z),sy*view_world.y,primary_y?depth_strength:0.0);
  SwissPBRPlane lz=swiss_layer_projection(pz,dx_z,dy_z,b,far_m,relief,vec2(sz*view_world.x,view_world.y),sz*view_world.z,primary_z?depth_strength:0.0);
  float exposed=smoothstep(.10,.45,1.0-clamp(n.y,0.0,1.0));
  float layer=mix(.22,.72,exposed)*mix(.62,1.0,patch);
  if(swiss_genuine_rock_enabled){
   // Favor the photographed angular cliff on exposed faces, with its
   // measured source width, not an exaggerated scale or invented noise.
   float near_scan=1.0-smoothstep(70.0,260.0,distance_m);
   layer=mix(layer,mix(.55,.88,exposed)*mix(.83,1.0,patch),near_scan);
  }
  vec3 marble=mx.color*w.x+my.color*w.y+mz.color*w.z;
  vec3 layered=lx.color*w.x+ly.color*w.y+lz.color*w.z;
  rock=mix(marble,layered,layer);
  float macro=smoothstep(55.0,135.0,distance_m)*(1.0-smoothstep(550.0,1450.0,distance_m));
  if(macro>.002){
   // A bounded low-frequency reflectance ratio derived from the genuine
   // scan, not enlarged synthetic boulders or added terrain displacement.
   vec3 scan=swiss_layer_macro(px,dx_x,dy_x,b)*w.x+swiss_layer_macro(py,dx_y,dy_y,b)*w.y+swiss_layer_macro(pz,dx_z,dy_z,b)*w.z;
   vec3 mean_scan=textureLod(swiss_layered_rock_color_height,vec2(.5),16.0).rgb;
   vec3 k=vec3(.2126,.7152,.0722);
   float rel=clamp(dot(scan,k)/max(.04,dot(mean_scan,k)),.70,1.32);
   rock*=mix(1.0,rel,.58*macro);
  }
  vec2 rx=mix(mx.slope,lx.slope,layer),ry=mix(my.slope,ly.slope,layer),rz=mix(mz.slope,lz.slope,layer);
  rock_slope=(vec3(0,rx.y,-sx*rx.x)*w.x+vec3(ry.x,0,-sy*ry.y)*w.y+vec3(sz*rz.x,rz.y,0)*w.z)*(swiss_genuine_rock_enabled?.88:.72);
  rock_rough=mix(dot(vec3(mx.roughness,my.roughness,mz.roughness),w),dot(vec3(lx.roughness,ly.roughness,lz.roughness),w),layer);
  rock_ao=mix(1.0,dot(vec3(lx.ao,ly.ao,lz.ao),w),layer);
  // Actual normalized scan elevations: local protrusions reveal stone and
  // troughs retain powder within the existing visual transition only.
  float h=dot(vec3(lx.height,ly.height,lz.height),w);
  float overlap=smoothstep(.015,.22,c.x)*smoothstep(.015,.22,c.y);
  float transfer=clamp((h-.5)*.34*overlap*mix(.72,1.0,layer)*(1.0-far_m),-.14,.14);
  transfer=clamp(transfer,-c.y,c.x);
  c.x-=transfer;c.y+=transfer;
 }
 if(c.x>.012){
  SwissPBRPlane powder=swiss_pbr_projection(snow_albedo,snow_normal,snow_roughness,py,dx_y,dy_y,SWISS_POWDER_SPAN,b,far_m,relief);
  // Muddy/clumped source restricted to thaw/scree margins, not spread
  // over otherwise clean summit powder.
  float dirty=min(.60,(1.0-c.x)*1.2)*mix(.42,1.0,1.0-smoothstep(2250.0,2650.0,p.y+1000.0))*mix(.65,1.0,patch);
  snow=powder.color;snow_rough=powder.roughness;
  vec2 snow_xy=powder.slope;
  if(dirty>.015){
   SwissPBRPlane weathered=swiss_pbr_projection(swiss_weathered_snow_albedo,swiss_weathered_snow_normal,swiss_weathered_snow_roughness,py,dx_y,dy_y,SWISS_WEATHERED_SPAN,b,far_m,relief);
   snow=mix(snow,weathered.color,dirty);
   snow_xy=mix(snow_xy,weathered.slope,dirty);
   snow_rough=mix(snow_rough,weathered.roughness,dirty);
  }
  snow_slope=vec3(snow_xy.x,0,-sy*snow_xy.y)*.65;
 }
 if(c.z>.012){
  SwissPBRPlane turf=swiss_pbr_projection(grass_albedo,grass_normal,grass_roughness,py,dx_y,dy_y,SWISS_MEADOW_SPAN,b,far_m,relief);
  grass=swiss_meadow_photographic(leafy_meadow,p.xz,turf.color,b,far_m);
  grass_slope=vec3(turf.slope.x,0,-sy*turf.slope.y)*.50;
  grass_rough=turf.roughness;
 }
 vec3 palette=swiss_palette(snow,rock,grass,c,p,n);
 if(swiss_genuine_rock_enabled && c.y>.012){
  // Replace only the original rock palette's arbitrary 86% gray mixing
  // and .36-.66 darkening with a restrained scan reflectance correction.
  // Snow, grass, physical exposure, sun and fog are exactly unchanged.
  float rock_l=dot(rock,vec3(.2126,.7152,.0722));
  float macro=swiss_noise(p.xz*.006+vec2(p.y*.002,-p.y*.003));
  float bedding=swiss_noise(vec2(p.x*.012+p.y*.021,p.z*.011-p.y*.008));
  float broad=mix(.82,1.04,smoothstep(.13,.88,macro));
  vec3 old_rock=mix(rock,rock_l*vec3(.80,.86,.88),.86)*mix(.36,.66,bedding);
  vec3 scan_rock=mix(rock,rock_l*vec3(.94,.97,.99),.24)*mix(.68,.92,bedding);
  float strength=1.0-smoothstep(90.0,240.0,distance_m);
  palette+=c.y*broad*strength*(scan_rock-old_rock);
 }
 color=swiss_apply_photo(palette,p,n,c,far_m);
 vec3 perturb=snow_slope*c.x+rock_slope*c.y+grass_slope*c.z;
 perturb-=n*dot(perturb,n);
 perturb*=min(1.0,.95/max(.001,length(perturb)));
 surface_normal=normalize(n+perturb*relief);
 roughness=mix(clamp(snow_rough*c.x+rock_rough*c.y+grass_rough*c.z,.48,.99),.90,1.0-relief);
 occlusion=mix(1.0,rock_ao,c.y*relief);
 specular=.26*c.x+.34*c.y+.22*c.z;
}
