shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert, specular_disabled;
// OpenGrass v0.3.1 derivative (MIT ©2026 javimosch), exact upstream and
// copyright notice in addons/open_grass_tirechaos. Stable exact terrain seats
// and actual contact-patch texture replace the upstream clumping, camera
// tile placement, heightmap and body-center disc. No root xz displacement.
uniform vec3 root_color : source_color=vec3(.07,.14,.04);
uniform vec3 tip_color : source_color=vec3(.38,.56,.18);
uniform vec3 dry_color : source_color=vec3(.64,.62,.30);
uniform float blade_height=.32;
uniform float blade_width=.022;
uniform float dryness=.18;
uniform float backlight=.8;
uniform float arch=.5;
uniform float flexibility=.9;
uniform vec2 wind_dir=vec2(.94,.33);
uniform float wind_strength=.35;
uniform float grass_clock=0.;
uniform vec3 stream_camera;
uniform vec2 core_fade=vec2(40.,54.);
uniform vec2 detail_fade=vec2(12.,21.);
uniform vec2 close_fade=vec2(7.,13.);
uniform sampler2D tread_atlas : filter_nearest, repeat_disable;
uniform sampler2D page_index : filter_nearest, repeat_disable;
uniform vec2 page_index_min;
uniform vec4 tread_pages[32]; // xy=8m world page; z=absolute epoch; w=active
uniform int atlas_columns=8;
uniform float trail_now=0.;
uniform float trail_recovery=16.;
uniform float trail_span=32.;
varying float t;
varying float dry;
varying float cover;
varying float shade;
varying float hue;
varying float pressed;
float hash(vec2 p) {
 vec3 q=fract(vec3(p.xyx)*.1031);
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
 vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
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
void vertex(){
 t=UV.y;
 vec3 root=MODEL_MATRIX[3].xyz; // actual CPU physical terrain seat
 float layer=INSTANCE_CUSTOM.a*2.;
 vec2 limits=layer<.5?core_fade:(layer<1.5?detail_fade:close_fade);
 float d=distance(root.xz,stream_camera.xz);
 // The original V3 stable stratum visibility envelope. Never select a
 // different root or LOD due to the actual camera's facing/direction.
 float remain=1.-smoothstep(limits.x,limits.y,d);
 float alive=smoothstep(INSTANCE_CUSTOM.b*.60,INSTANCE_CUSTOM.b*.60+.40,remain);
 alive*=smoothstep(.20,.55,distance(root+vec3(0.,blade_height*.8,0.),stream_camera));
 if(alive<=.001){VERTEX=root;NORMAL=vec3(0.,1.,0.);cover=0.;shade=1.;dry=0.;hue=0.;pressed=0.;}
 else{
  // Independent deterministic blade, not a tuft; varied height, yaw, and
  // broad source meadow wind/rounded-normal soft surface lighting.
  float wet=INSTANCE_CUSTOM.g;
  float tuft=noise(root.xz*.8);
  float h=blade_height*(.59+.66*hash(root.xz+3.1))*(.76+.45*tuft)*mix(.82,1.16,wet)*alive;
  float yaw=hash(root.xz+7.9)*TAU;
  vec3 side=vec3(cos(yaw),0.,sin(yaw));
  vec3 front=vec3(-side.z,0.,side.x);
  float lean=.48+.68*hash(root.xz+11.3);
  float gust=noise(root.xz*.09-wind_dir*grass_clock*.9);
  float flutter=sin(grass_clock*(2.2+wind_strength*3.)+hash(root.xz)*TAU);
  vec2 bend=front.xz*lean*(1.-.6*wind_strength)+wind_dir*wind_strength*flexibility*(.55+1.1*gust*gust+.08*flutter);
  vec3 tr=trodden(root.xz);
  pressed=tr.z;
  if(pressed>0.)bend=mix(bend,tr.xy*(1.15+.30*hash(root.xz+5.)),pressed);
  float b=min(length(bend),1.3);
  vec2 off=b>.001?normalize(bend)*b:vec2(0.);
  vec3 v=root;
  v.xz+=off*h*t*t*.85;
  // Source OpenGrass arch, positive-contact compression, gradual recovery.
  v.y+=h*(t*(1.-.35*b*t)-arch*b*t*t*t)*(1.-.88*pressed);
  // Actual meadow leaf: narrow grounded stem, a fuller mid-leaf and
  // a fine tapered tip, rather than a straight wide-bottom spear.
  float shape=mix(.22,1.,smoothstep(0.,.30,t))*(1.-.94*smoothstep(.38,1.,t));
  // Upstream subpixel width/coverage anti-shimmer, capped to avoid
  // oversized far grass or covering the tire in a low Skate camera.
  float hw=.5*blade_width*shape*mix(.85,1.18,INSTANCE_CUSTOM.r)*alive;
  float depth=length((VIEW_MATRIX*vec4(v,1.)).xyz);
  float px=(PROJECTION_MATRIX[3][3]>.5?2.:2.*depth)/(max(.05,abs(PROJECTION_MATRIX[1][1]))*VIEWPORT_SIZE.y);
  float wide=min(max(hw,.22*px*step(.001,alive)),max(hw,blade_width*1.35));
  cover=hw/max(wide,.0001);
  v+=side*(UV.x*2.-1.)*wide;
  VERTEX=v;
  NORMAL=normalize(vec3(0.,1.,0.)+side*(UV.x-.5)*.8+front*.35);
  float roll=noise(root.xz*.16-wind_dir*grass_clock*.7);
  shade=mix(.88,1.13,smoothstep(.25,.75,roll*.65+noise(root.xz*.045+13.)*.35));
  shade*=1.+.11*pressed;
  dry=smoothstep(1.-dryness-.15,1.-dryness+.15,noise(root.xz*.12)*.75+hash(root.xz+23.)*.25)*(1.-wet*.45);
  hue=INSTANCE_CUSTOM.r;
 }
}
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
 // Keep actual V3 upward-facing soft grass lighting on either face;
 // the upstream custom light was visibly too dark on Compatibility.
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,.76));
 vec3 tip=mix(tip_color,dry_color,dry);
 vec3 c=mix(root_color,tip,smoothstep(0.,.85,t));
 ALBEDO=mix(mix(root_color,tip,.45),c,clamp(cover*1.5,0.,1.))*shade*mix(.91,1.09,hue);
 AO=mix(.65,1.,smoothstep(0.,.7,t));
 AO_LIGHT_AFFECT=.8;
 // Built-in V3 diffuse and backlight produce consistent native/GL
 // illumination; upstream thin-blade transmission remains tip-weighted.
 BACKLIGHT=ALBEDO*.25*backlight*smoothstep(.08,.85,t)*(1.-pressed*.35);
 ROUGHNESS=.89;
}
