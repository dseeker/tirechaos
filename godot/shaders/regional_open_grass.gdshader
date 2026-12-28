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
// Actual connected photographed Grass Medium 02 leaf albedo derivative.
// This extra detail remains independently reversible and near-camera only.
uniform bool leaf_albedo_enabled=false;
uniform bool natural_form_enabled=false;
// Exact projected source alpha width distribution and bounded radial
// area fade, without changing original mesh, root or alpha pipeline.
uniform bool source_area_transition_enabled=false;
uniform bool source_area_low_profile=false;
uniform sampler2D leaf_albedo_texture:source_color,repeat_disable,filter_linear_mipmap;
uniform vec3 leaf_source_mean:source_color=vec3(.4761915,.5063328,.3426212);

#include "res://shaders/open_grass_contact_lookup.gdshaderinc"
#include "res://shaders/open_grass_source_leaf_form.gdshaderinc"
varying float t;
varying float dry;
varying float cover;
varying float shade;
varying float hue;
varying float pressed;
varying float leaf_detail;
float hash(vec2 p) {
 vec3 q=fract(vec3(p.xyx)*.1031);
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
 vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
void vertex(){
 t=UV.y;
 vec3 root=MODEL_MATRIX[3].xyz; // actual CPU physical terrain seat
 // Deterministic per-blade knot placement with the same 3/5 triangles,
 // preserving every original world root, draw count and residency budget.
 if(natural_form_enabled && t>0. && t<1.)t=pow(t,mix(.84,1.22,hash(root.xz+62.07)));
 float layer=INSTANCE_CUSTOM.a*2.;
 vec2 limits=layer<.5?core_fade:(layer<1.5?detail_fade:close_fade);
 float d=distance(root.xz,stream_camera.xz);
 leaf_detail=1.0-smoothstep(8.0,18.0,d);
 // The original V3 stable stratum visibility envelope. Never select a
 // different root or LOD due to the actual camera's facing/direction.
 float remain=1.-smoothstep(limits.x,limits.y,d);
 float radial_alive=smoothstep(INSTANCE_CUSTOM.b*.60,INSTANCE_CUSTOM.b*.60+.40,remain);
 float eye_guard=smoothstep(.20,.55,distance(root+vec3(0.,blade_height*.8,0.),stream_camera));
 float alive=radial_alive*eye_guard;
 float geometry_alive=alive;
 if(source_area_transition_enabled){
  // Width and height together approximate projected area. Preserve the
  // original full visibility and eye guard, but distribute radial area
  // gradually. Preserve the original linear collapse near zero.
  float area_scale=mix(radial_alive,sqrt(max(radial_alive,0.)),smoothstep(.005,.08,radial_alive));
  geometry_alive=area_scale*eye_guard;
 }
 if(alive<=.001){VERTEX=root;NORMAL=vec3(0.,1.,0.);cover=0.;shade=1.;dry=0.;hue=0.;pressed=0.;}
 else{
  // Independent deterministic blade, not a tuft; varied height, yaw, and
  // broad source meadow wind/rounded-normal soft surface lighting.
  float wet=INSTANCE_CUSTOM.g;
  float tuft=noise(root.xz*.8);
  float h=blade_height*(.59+.66*hash(root.xz+3.1))*(.76+.45*tuft)*mix(.82,1.16,wet)*geometry_alive;
  float yaw=hash(root.xz+7.9)*TAU;
  vec3 side=vec3(cos(yaw),0.,sin(yaw));
  vec3 front=vec3(-side.z,0.,side.x);
  float lean=.48+.68*hash(root.xz+11.3);
  float gust=noise(root.xz*.09-wind_dir*grass_clock*.9);
  float flutter=sin(grass_clock*(2.2+wind_strength*3.)+hash(root.xz)*TAU);
  vec2 bend=front.xz*lean*(1.-.6*wind_strength)+wind_dir*wind_strength*flexibility*(.55+1.1*gust*gust+.08*flutter);
  // Measured 2D photographic shape, authored deterministic 3D posture.
  // Stable root/seed and strata stay exactly unchanged.
  float natural_length=blade_height;
  float natural_width=blade_width;
  float twist=0.;
  float curve_sign=1.;
  float pitch=0.;
  vec2 source_form=vec2(0.);
  if(natural_form_enabled){
   source_form=open_grass_source_leaf_form(t);
   float basal=step(.24,hash(root.xz+41.1));
   // Most leaves arch low to form a plush layered sward; a minority
   // remain more upright and elongated. Distinct from geometric tufts.
   natural_length=blade_height*mix(.83,1.28,hash(root.xz+32.3))*mix(.89,1.14,wet)*mix(1.14,1.0,basal);
   h=natural_length*geometry_alive;
   natural_width=clamp(natural_length*OPEN_GRASS_LEAF_ASPECT*mix(.75,1.58,hash(root.xz+64.1)),blade_width*.62,blade_width*1.58);
   pitch=mix(.18,.62,hash(root.xz+55.2))*basal;
   lean=mix(.36,1.13,hash(root.xz+11.3))*mix(.72,1.16,basal);
   bend=front.xz*lean+wind_dir*wind_strength*flexibility*(.44+.88*gust*gust+.07*flutter);
   twist=(hash(root.xz+20.4)-.5)*.92*t;
   curve_sign=hash(root.xz+91.4)>.5?1.:-1.;
  }
  vec3 tr=trodden(root.xz);
  pressed=tr.z;
  if(pressed>0.){
   vec2 travel=tr.xy;
   if(natural_form_enabled){
    // True measured tread direction and strength/footprint remain
    // authoritative; individual leaves flex slightly to either side.
    float scatter=(hash(root.xz+77.71)-.5)*.36*pressed;
    travel=vec2(travel.x*cos(scatter)-travel.y*sin(scatter),travel.x*sin(scatter)+travel.y*cos(scatter));
   }
   bend=mix(bend,travel*(1.15+.30*hash(root.xz+5.)),pressed);
  }
  float b=min(length(bend),1.3);
  vec2 off=b>.001?normalize(bend)*b:vec2(0.);
  vec3 v=root;
  v.xz+=off*h*t*t*.85;
  // Source OpenGrass arch, positive-contact compression, gradual recovery.
  v.y+=h*(t*(1.-.35*b*t)-arch*b*t*t*t)*(1.-.88*pressed);
  // Actual meadow leaf: narrow grounded stem, a fuller mid-leaf and
  // a fine tapered tip, rather than a straight wide-bottom spear.
  float shape=mix(.22,1.,smoothstep(0.,.30,t))*(1.-.94*smoothstep(.38,1.,t));
  if(source_area_transition_enabled && !natural_form_enabled){
   // Exact existing 3/5-triangle ring profile trapezoid integrals.
   // Normalize measured source alpha silhouette widths to the original
   // full-size planar leaf area, not to an arbitrary larger blade.
   float area_norm=(layer<.5||source_area_low_profile)?.90107863:.88369366;
   shape=open_grass_source_leaf_form(t).x*area_norm;
  }
  vec3 blade_side=side;
  vec3 blade_front=front;
  if(natural_form_enabled){
   shape=source_form.x;
   // Actual projected lateral leaf center profile, mirrored per root,
   // laid into a deterministic 3D posture. Starts exactly at the seat.
   v=root;
   v.xz+=off*h*(.13*t+.86*t*t)+side.xz*source_form.y*h*curve_sign;
   v.y+=h*max(.025*t,t*(1.-pitch*t-.28*b*t)-.30*b*t*t*t)*(1.-.88*pressed);
   blade_side=side*cos(twist)+front*sin(twist);
   blade_front=front*cos(twist)-side*sin(twist);
  }
  // Upstream subpixel width/coverage anti-shimmer, capped to avoid
  // oversized far grass or covering the tire in a low Skate camera.
  float hw=.5*blade_width*shape*mix(.85,1.18,INSTANCE_CUSTOM.r)*geometry_alive;
  if(natural_form_enabled)hw=.5*natural_width*shape*geometry_alive;
  float depth=length((VIEW_MATRIX*vec4(v,1.)).xyz);
  float px=(PROJECTION_MATRIX[3][3]>.5?2.:2.*depth)/(max(.05,abs(PROJECTION_MATRIX[1][1]))*VIEWPORT_SIZE.y);
  float wide=min(max(hw,.22*px*step(.001,alive)),max(hw,(natural_form_enabled?natural_width:blade_width)*1.35));
  if(source_area_transition_enabled){
   // The subpixel safety floor follows the same fade area instead of
   // holding an opaque wide stripe until the final root collapse.
   float floor_px=.22*px*geometry_alive*step(.001,alive);
   float visual_cap=(natural_form_enabled?natural_width:blade_width)*1.35*geometry_alive;
   wide=min(max(hw,floor_px),max(hw,visual_cap));
  }
  cover=hw/max(wide,.0001);
  v+=blade_side*(UV.x*2.-1.)*wide;
  VERTEX=v;
  NORMAL=normalize(vec3(0.,1.,0.)+blade_side*(UV.x-.5)*.8+blade_front*.35);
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
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,natural_form_enabled?.65:.76));
 vec3 tip=mix(tip_color,dry_color,dry);
 vec3 c=mix(root_color,tip,smoothstep(0.,.85,t));
 ALBEDO=mix(mix(root_color,tip,.45),c,clamp(cover*1.5,0.,1.))*shade*mix(.91,1.09,hue);
 if(leaf_albedo_enabled){
  // Existing real mesh UV.y is physiological root-to-tip; alternate the
  // transverse UV with the existing deterministic hue to avoid one repeat.
  vec2 leaf_uv=vec2(mix(UV.x,1.0-UV.x,step(.5,hue)),t);
  vec2 dx=dFdx(leaf_uv),dy=dFdy(leaf_uv);
  if(leaf_detail>.001){
   vec3 real_leaf=textureGrad(leaf_albedo_texture,leaf_uv,dx,dy).rgb;
   // Preserve the established overall local palette and moisture while
   // retaining actual relative photographed leaf reflectance/veins. No
   // procedural micro-noise, generated normal or new silhouette.
   vec3 relative=clamp(real_leaf/max(leaf_source_mean,vec3(.02)),vec3(.52),vec3(1.48));
   ALBEDO*=mix(vec3(1.),relative,.65*leaf_detail*(1.-dry*.4));
  }
 }

 AO=mix(.65,1.,smoothstep(0.,.7,t));
 AO_LIGHT_AFFECT=.8;
 // Built-in V3 diffuse and backlight produce consistent native/GL
 // illumination; upstream thin-blade transmission remains tip-weighted.
 BACKLIGHT=ALBEDO*.25*backlight*smoothstep(.08,.85,t)*(1.-pressed*.35);
 ROUGHNESS=.89;
}
