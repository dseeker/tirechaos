// Shared OpenGrass v0.3.1 derivative: actual source solver contact atlas.
// The identical four-cell page-indexed recovery sample drives blade and ground.
uniform sampler2D tread_atlas : filter_nearest, repeat_disable;
uniform sampler2D page_index : filter_nearest, repeat_disable;
uniform vec2 page_index_min;
uniform vec4 tread_pages[32]; // xy=8m world page; z=absolute epoch; w=active
uniform int atlas_columns=8;
uniform float trail_now=0.;
uniform float trail_recovery=16.;
uniform float trail_span=32.;
// Source OpenGrass four-cell interpolation, but metric sparse pages instead
// of one camera wrapping window. A page's own time epoch is absolute.
int page_slot(vec2 page){
 ivec2 q=ivec2(page-page_index_min);
 ivec2 sz=textureSize(page_index,0);
 if(any(lessThan(q,ivec2(0)))||any(greaterThanEqual(q,sz)))return -1;
 int slot=int(round(texelFetch(page_index,q,0).r*255.))-1;
 if(slot<0||slot>=32)return -1;
 if(tread_pages[slot].w>.5&&all(equal(tread_pages[slot].xy,page)))return slot;
 return -1;
}
vec3 trodden(vec2 at) {
 vec2 page=floor(at/8.0);
 int slot=page_slot(page);
 if(slot<0)return vec3(0.);
 vec2 p=(at-page*8.0)*32.0-0.5;
 ivec2 ix=ivec2(floor(p));vec2 f=p-floor(p);
 vec3 total=vec3(0.);
 for(int n=0;n<4;n++){
  ivec2 o=ivec2(n%2,n/2);
  ivec2 c=ix+o;
  int use_slot=slot;
  // Actual four-neighbour interpolation across sparse page boundaries,
  // not clamped edges that can create a visible 8m discontinuity.
  if(any(lessThan(c,ivec2(0)))||any(greaterThan(c,ivec2(255)))){
   vec2 shift=floor(vec2(c)/256.0);
   use_slot=page_slot(page+shift);c=ivec2(vec2(c)-shift*256.0);
  }
  if(use_slot<0)continue;
  ivec2 origin=ivec2(use_slot%atlas_columns,use_slot/atlas_columns)*256;
  vec4 v=texelFetch(tread_atlas,origin+c,0);
  float k=v.b*(1.-smoothstep(trail_recovery*.4,trail_recovery,max(0.,trail_now-(tread_pages[use_slot].z+v.a*trail_span))));
  vec2 w=mix(1.-f,f,vec2(o));
  total+=vec3((v.rg*2.-1.)*k,k)*w.x*w.y;
 }
 return vec3(total.xy/max(total.z,.001),total.z);
}
