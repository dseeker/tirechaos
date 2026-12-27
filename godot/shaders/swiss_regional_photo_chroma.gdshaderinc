// Geo-aligned area-averaged 0.5m source CHROMA (not albedo or irradiance).
// RGBA data, deliberately NO source_color transfer function. Source shadow
// confidence is already premultiplied into the RGB ratio before mip filtering.
uniform bool regional_photo_chroma_enabled=false;
uniform sampler2DArray regional_photo_chroma:repeat_disable,filter_linear_mipmap_anisotropic;
uniform vec4 regional_photo_tiles[4]; // xz origin, valid, reserved
bool regional_photo_neighbor(vec2 p){
 for(int i=0;i<4;i++){if(regional_photo_tiles[i].z>.5&&distance(regional_photo_tiles[i].xy,p)<.01)return true;}
 return false;
}
vec3 swiss_regional_photo_apply(vec3 base,vec3 p,vec3 n,vec3 cover,float far_m){
 if(!regional_photo_chroma_enabled)return base;
 vec2 dx=dFdx(p.xz)/160.0,dy=dFdy(p.xz)/160.0;
 vec3 deviation=vec3(0.0);
 float total=0.0;
 for(int i=0;i<4;i++){
  vec4 tile=regional_photo_tiles[i];
  if(tile.z<.5)continue;
  vec2 q=p.xz-tile.xy;
  if(any(lessThan(q,vec2(-.25)))||any(greaterThan(q,vec2(160.25))))continue;
  // Half-pixel interpolation over internal edges (0.5m original area
  // averages). Only fade at the actual perimeter of resident coverage.
  vec2 enter=smoothstep(vec2(-.25),vec2(.25),q);
  vec2 leave=vec2(1.)-smoothstep(vec2(159.75),vec2(160.25),q);
  float w=enter.x*enter.y*leave.x*leave.y;
  float fade=1.;
  if(!regional_photo_neighbor(tile.xy+vec2(-160.,0.)))fade*=smoothstep(0.,8.,q.x);
  if(!regional_photo_neighbor(tile.xy+vec2(160.,0.)))fade*=smoothstep(0.,8.,160.-q.x);
  if(!regional_photo_neighbor(tile.xy+vec2(0.,-160.)))fade*=smoothstep(0.,8.,q.y);
  if(!regional_photo_neighbor(tile.xy+vec2(0.,160.)))fade*=smoothstep(0.,8.,160.-q.y);
  vec3 ratio=.35+1.45*textureGrad(regional_photo_chroma,vec3(clamp(q/160.,vec2(0.),vec2(1.)),float(i)),dx,dy).rgb;
  deviation+=(ratio-vec3(1.))*w*fade;
  total+=w;
 }
 if(total<.00001)return base;
 float projected=smoothstep(.22,.74,n.y);
 float snow_guard=mix(1.,.12,smoothstep(.12,.78,cover.x));
 float strength=mix(.36,.45,far_m)*projected*snow_guard;
 vec3 k=vec3(.2126,.7152,.0722);
 vec3 tinted=base*(vec3(1.)+strength*deviation/total);
 // Intrinsic PBR luminance is preserved, rather than baking source light.
 return tinted*(dot(base,k)/max(.00001,dot(tinted,k)));
}
