shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert, specular_disabled, alpha_to_coverage;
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
uniform sampler2D leaf_albedo_texture:source_color,repeat_disable,filter_linear_mipmap;
uniform vec3 leaf_source_mean:source_color=vec3(.4761915,.5063328,.3426212);
// Exact photographed one-leaf alpha and existing CC0 source turf palette.
// This resource is close-layer only and independently opt-in.
uniform sampler2D pasture_alpha_source:repeat_disable,filter_linear_mipmap;
uniform sampler2D pasture_ground_source:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform bool photographic_floor=false;

#include "res://shaders/open_grass_contact_lookup.gdshaderinc"
#include "res://shaders/open_grass_source_leaf_form.gdshaderinc"
varying float t;
varying float dry;
varying float cover;
varying float shade;
varying float hue;
varying float pressed;
varying float leaf_detail;
varying float pasture_detail;
varying float pasture_shape_interp;
varying vec2 pasture_root_uv;
varying float leaf_seed;
float hash(vec2 p) {
 vec3 q=fract(vec3(p.xyx)*.1031);
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
 vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
float floor_hash(vec2 p){return fract(sin(dot(p,vec2(123.31,251.17)))*43758.5453);}
float floor_noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(floor_hash(i),floor_hash(i+vec2(1,0)),f.x),mix(floor_hash(i+vec2(0,1)),floor_hash(i+vec2(1,1)),f.x),f.y);}
void vertex(){
 t=UV.y;
 float leaf_id=UV2.x;
 vec3 root=MODEL_MATRIX[3].xyz; // actual CPU physical terrain seat
 // Deterministic per-blade knot placement with the same 3/5 triangles,
 // preserving every original world root, draw count and residency budget.
 leaf_seed=hash(root.xz+leaf_id*vec2(71.3,18.2)+62.07);
 if(natural_form_enabled && t>0. && t<1.)t=pow(t,mix(.84,1.22,leaf_seed));
 float layer=INSTANCE_CUSTOM.a*2.;
 vec2 limits=layer<.5?core_fade:(layer<1.5?detail_fade:close_fade);
 float d=distance(root.xz,stream_camera.xz);
 pasture_detail=(1.-smoothstep(3.,7.,d))*step(1.5,layer);
 pasture_shape_interp=1.;pasture_root_uv=root.xz/1.35;
 if(photographic_floor){vec2 p=root.xz+2.6*(vec2(floor_noise(root.xz*.12),floor_noise(root.xz*.12+19.7))-.5);pasture_root_uv=mat2(vec2(cos(-.61),sin(-.61)),vec2(-sin(-.61),cos(-.61)))*p/2.;}
 leaf_detail=1.0-smoothstep(8.0,18.0,d);
 // The original V3 stable stratum visibility envelope. Never select a
 // different root or LOD due to the actual camera's facing/direction.
 float remain=1.-smoothstep(limits.x,limits.y,d);
 float alive=smoothstep(INSTANCE_CUSTOM.b*.60,INSTANCE_CUSTOM.b*.60+.40,remain);
 // Keep more of the close ground sward physically visible at action-camera height;
 // roots/streaming unchanged, continuous root-level visibility envelope.
 float eye_height=mix(blade_height*.8,.078,pasture_detail);
 alive*=smoothstep(mix(.20,.10,pasture_detail),mix(.55,.32,pasture_detail),distance(root+vec3(0.,eye_height,0.),stream_camera));
 if(alive<=.001){VERTEX=root;NORMAL=vec3(0.,1.,0.);cover=0.;shade=1.;dry=0.;hue=0.;pressed=0.;}
 else{
  // Independent deterministic blade, not a tuft; varied height, yaw, and
  // broad source meadow wind/rounded-normal soft surface lighting.
  float wet=INSTANCE_CUSTOM.g;
  float tuft=noise(root.xz*.8);
  float h=blade_height*(.59+.66*hash(root.xz+3.1))*(.76+.45*tuft)*mix(.82,1.16,wet)*alive;
  float yaw=hash(root.xz+7.9)*TAU+leaf_id*mix(1.05,2.4,hash(root.xz+77.3));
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
   h=natural_length*alive;
   natural_width=clamp(natural_length*OPEN_GRASS_LEAF_ASPECT*mix(.75,1.58,hash(root.xz+64.1)),blade_width*.62,blade_width*1.58);
   pitch=mix(.18,.62,hash(root.xz+55.2))*basal;
   lean=mix(.36,1.13,hash(root.xz+11.3))*mix(.72,1.16,basal);
   bend=front.xz*lean+wind_dir*wind_strength*flexibility*(.44+.88*gust*gust+.07*flutter);
   // Published perennial ryegrass leaf 2-4mm (occasional 6mm),
   // 5-14cm length, Irish grazed sward 4-10cm. Art candidate uses
   // source measured projected aspect and real-scale range, not species ID.
   float micro=noise(root.xz*12.7);float size_noise=.65*hash(root.xz+32.3)+.35*micro;
   float sward_length=mix(.070,.140,mix(size_noise,leaf_seed,leaf_id*.62))*mix(.91,1.08,wet)*mix(1.,.84,leaf_id);
   float sward_width=clamp(sward_length*OPEN_GRASS_LEAF_ASPECT*mix(.72,1.12,mix(hash(root.xz+64.1),leaf_seed,leaf_id*.55)),.002,.006);
   natural_length=mix(natural_length,sward_length,pasture_detail);h=natural_length*alive;
   natural_width=mix(natural_width,sward_width,pasture_detail);
   pitch=mix(pitch,mix(.08,.27,hash(root.xz+55.2)),pasture_detail);
   lean=mix(lean,mix(.30,.72,hash(root.xz+11.3)),pasture_detail);
   bend=front.xz*lean+wind_dir*wind_strength*flexibility*(.44+.88*gust*gust+.07*flutter);
   twist=(hash(root.xz+20.4)-.5)*mix(.92,.56,pasture_detail)*t;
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
  vec3 blade_side=side;
  vec3 blade_front=front;
  if(natural_form_enabled){
   shape=source_form.x;
   // Actual projected lateral leaf center profile, mirrored per root,
   // laid into a deterministic 3D posture. Starts exactly at the seat.
   v=root;
   v.xz+=off*h*(.13*t+.86*t*t)+side.xz*source_form.y*h*curve_sign;
   v.y+=h*max(.025*t,t*(1.-pitch*t-.28*b*t)-.30*b*t*t*t)*(1.-.88*pressed);
   // Smooth lower curvature and measured edge, four interior mesh knots.
   vec2 curved=off*h*(.08*t+.71*t*t+.21*t*t*t)+side.xz*source_form.y*h*curve_sign;
   float curved_y=h*t*(1.-(.10+.18*pitch+.10*b)*t-.09*b*t*t)*(1.-.88*pressed);
   v.xz=mix(v.xz,root.xz+curved,pasture_detail);v.y=mix(v.y,root.y+max(0.,curved_y),pasture_detail);
   pasture_shape_interp=max(.001,shape);
   blade_side=side*cos(twist)+front*sin(twist);
   blade_front=front*cos(twist)-side*sin(twist);
  }
  // Upstream subpixel width/coverage anti-shimmer, capped to avoid
  // oversized far grass or covering the tire in a low Skate camera.
  float hw=.5*blade_width*shape*mix(.85,1.18,INSTANCE_CUSTOM.r)*alive;
  if(natural_form_enabled)hw=.5*natural_width*shape*alive;
  float depth=length((VIEW_MATRIX*vec4(v,1.)).xyz);
  float px=(PROJECTION_MATRIX[3][3]>.5?2.:2.*depth)/(max(.05,abs(PROJECTION_MATRIX[1][1]))*VIEWPORT_SIZE.y);
  float wide=min(max(hw,.52*px*step(.001,alive)),max(hw,(natural_form_enabled?natural_width:blade_width)*1.35));
  cover=hw/max(wide,.0001);
  // Actual alpha is parameterized in the measured maximum leaf width;
  // retain geometric support/AA width and trim excess between curve knots.
  pasture_shape_interp*=wide/max(hw,.0001);
  // Supplemental leaf bases share the same actual source root/pressure;\n  // <4mm cosmetic lateral offset, no terrain seat or atlas rewrite.\n  v.xz+=side.xz*leaf_id*.004;\n  v+=blade_side*(UV.x*2.-1.)*wide;
  VERTEX=v;
  NORMAL=normalize(vec3(0.,1.,0.)+blade_side*(UV.x-.5)*.8+blade_front*.35);
  float roll=noise(root.xz*.16-wind_dir*grass_clock*.7);
  shade=mix(.88,1.13,smoothstep(.25,.75,roll*.65+noise(root.xz*.045+13.)*.35));
  shade*=1.+.11*pressed;
  dry=smoothstep(1.-dryness-.15,1.-dryness+.15,noise(root.xz*.12)*.75+hash(root.xz+23.)*.25)*(1.-wet*.45);
  hue=mix(INSTANCE_CUSTOM.r,leaf_seed,leaf_id*.38);
 }
}
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
 // Keep actual V3 upward-facing soft grass lighting on either face;
 // the upstream custom light was visibly too dark on Compatibility.
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,natural_form_enabled?.52:.76));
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

 // Source-aligned palette at the actual root, not screen-space wallpaper.
 // Exact same licensed short-grass albedo as terrain material color_0;
 // this is palette blending, not a claim of exact macro terrain pixel.
 if(pasture_detail>.001){
  vec3 ground_color=texture(pasture_ground_source,pasture_root_uv).rgb;
  ALBEDO=mix(ALBEDO,ground_color,mix(.28,.65,pressed)*pasture_detail*(1.-smoothstep(.0,.48,t)));
 }
 vec2 silhouette_uv=vec2(.5+(UV.x-.5)*pasture_shape_interp,t);
 float authored_alpha=0.;
 if(silhouette_uv.x>=0.&&silhouette_uv.x<=1.)authored_alpha=texture(pasture_alpha_source,silhouette_uv).r;
 // Real source alpha feather; native alpha-to-coverage only on close material.
 // Exact original stock/photo-form resource is not changed.
 ALPHA=mix(1.,authored_alpha,pasture_detail);
 ALPHA_SCISSOR_THRESHOLD=.39;
 ALPHA_ANTIALIASING_EDGE=.25;
 ALPHA_TEXTURE_COORDINATE=silhouette_uv*vec2(64.,256.);
 AO=mix(.48,1.,smoothstep(0.,.7,t));
 AO_LIGHT_AFFECT=.8;
 // Built-in V3 diffuse and backlight produce consistent native/GL
 // illumination; upstream thin-blade transmission remains tip-weighted.
 BACKLIGHT=ALBEDO*.25*backlight*smoothstep(.08,.85,t)*(1.-pressed*.35);
 ROUGHNESS=.89;
}
