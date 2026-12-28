uniform sampler2D landcover_weights:filter_linear,repeat_disable;
uniform sampler2D landcover_light_normals:filter_linear,repeat_disable;
uniform bool use_highland_light_field=false;
uniform vec2 landcover_min;
uniform vec2 landcover_span;
uniform vec2 landcover_size;
uniform bool highland=false;
uniform bool distant_backdrop=false;
uniform float wind_clock=0.0;
uniform vec4 metric_scale=vec4(1.35,2.0,2.0,1.0);
uniform sampler2D color_0:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D color_1:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D color_2:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D color_3:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D macro_15:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D macro_90:source_color,repeat_enable,filter_linear_mipmap;
// Actual existing licensed ambientCG Grass005 PBR source; only opted-in
// individual blade field. No green blanket over mapped bare/rock/withered ground.
uniform bool open_grass_turf=false;
// Separately reversible opt-in. Ground reflects the actual compressed
// habitat, not an approximated body center or an extra track decal.
uniform bool open_grass_ground_contact=false;
uniform bool meadow_turf_calibration=false;
// Independent default-off native appearance option. Same actual contact
// map/width/time; avoid replacing living turf with mostly dark earth.
uniform bool meadow_contact_leaf_preserve=false;
#include "res://shaders/open_grass_contact_lookup.gdshaderinc"
uniform sampler2D meadow_turf_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D meadow_turf_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 world_p;
varying vec3 world_n;
vec2 cover_field_uv(vec3 p){
 vec2 uv=clamp((p.xz-landcover_min)/landcover_span,vec2(0),vec2(1));
 return (uv*(landcover_size-1.0)+.5)/landcover_size;
}
vec4 cover_weights(vec3 p){
 vec4 w=texture(landcover_weights,cover_field_uv(p));
 return w/max(.01,dot(w,vec4(1.0)));
}
vec3 cover_light_normal(vec3 p,vec3 source_normal,float distance_m){
 if(!use_highland_light_field)return normalize(source_normal);
 // The global footprint normal is sampled identically on every visible
 // tile and seam; retain original physical detail at close tire range.
 vec3 broad=normalize(texture(landcover_light_normals,cover_field_uv(p)).rgb*2.0-1.0);
 return normalize(mix(normalize(source_normal),broad,smoothstep(22.0,115.0,distance_m)));
}
mat2 cover_rotation(float angle){return mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));}
vec2 terrain_uv(vec2 p,float scale,float angle){return cover_rotation(angle)*p/scale;}
float cover_hash(vec2 p){return fract(sin(dot(p,vec2(123.31,251.17)))*43758.5453);}
float cover_noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(cover_hash(i),cover_hash(i+vec2(1,0)),f.x),mix(cover_hash(i+vec2(0,1)),cover_hash(i+vec2(1,1)),f.x),f.y);}
vec2 cover_domain(vec2 p){
 // Continuous world-space warp shared by every PBR channel. Large low
 // frequency warp breaks visible tile rows; near texel scale is preserved.
 return p+2.6*(vec2(cover_noise(p*.12),cover_noise(p*.12+19.7))-.5);
}
vec3 scan_sample(sampler2D tex,vec2 uv,float foot){return textureGrad(tex,uv,dFdx(uv)*foot,dFdy(uv)*foot).rgb;}
vec3 scan_color(vec4 w,vec2 a,vec2 b,vec2 c,vec2 d,float foot){
 return scan_sample(color_0,a,foot)*w.x+scan_sample(color_1,b,foot)*w.y+scan_sample(color_2,c,foot)*w.z+scan_sample(color_3,d,foot)*w.w;
}
vec3 macro_grade(vec3 base,vec3 p,float distance_m,bool web){
 // Real source aerial scans. Center modulation on actual measured source
 // mean luminance in each renderer color space (no global brightness lift).
 vec2 macro_p=p.xz+12.0*(vec2(cover_noise(p.xz*.014),cover_noise(p.xz*.014+7.13))-.5);
 float l15=dot(texture(macro_15,terrain_uv(macro_p,15.0,.38)).rgb,vec3(.2126,.7152,.0722));
 float l90=dot(texture(macro_90,terrain_uv(macro_p,90.0,-.66)).rgb,vec3(.2126,.7152,.0722));
 float small=clamp(l15/(web?.380:.126)-1.0,-.55,.55);
 float broad=clamp(l90/(web?.295:.074)-1.0,-.55,.55);
 float influence=mix(.17,.43,smoothstep(12.0,160.0,distance_m));
 vec3 c=base*(1.0+(.50*small+.50*broad)*influence);
 float lum=dot(c,vec3(.2126,.7152,.0722));
 // Irish low sunlight irradiance is still too strong in Compatibility;
 // retain neutral existing turf calibration, with no separate far-ring hue.
 if(web){
  vec3 tone=highland?vec3(.91,.93,.97):vec3(.82,.93,.90);
  return mix(c,vec3(lum),highland?.24:.35)*tone*(highland?.94:.76);
 }
 return mix(c,vec3(lum),.18)*(highland?vec3(.96,.98,1.0):vec3(.91,1.0,.94));
}

float meadow_turf_weight(vec4 w,float dist){
 if(!open_grass_turf||distant_backdrop)return 0.0;
 float green=highland?w.x:w.x+w.y*.72;
 float weight=meadow_turf_calibration?(highland?.60:.80):(highland?.34:.63);
 return smoothstep(.18,.75,green)*(1.0-smoothstep(14.0,65.0,dist))*weight;
}
vec2 meadow_turf_uv(vec2 p){return terrain_uv(p,1.35,.17);}
vec3 meadow_turf_color_blend(vec3 base,vec2 p,vec4 w,float dist){
 float k=meadow_turf_weight(w,dist);
 if(k<.001)return base;
 return mix(base,texture(meadow_turf_color,meadow_turf_uv(p)).rgb,k);
}
vec3 meadow_turf_normal_decode(vec2 p){
 vec2 xy=transpose(cover_rotation(.17))*(texture(meadow_turf_normal,meadow_turf_uv(p)).xy*2.0-1.0);
 xy*=min(1.0,.999/max(length(xy),.001));
 return vec3(xy,sqrt(max(.001,1.0-dot(xy,xy))));
}

// Atlas lookup in unwarped metric world coordinates: no extension of the
// loaded tire width. Avoid per-fragment atlas work on the legacy shader,
// in distant scenic aprons, or where the contact would be subpixel.
float meadow_contact_amount(vec3 p,float dist){
 if(!open_grass_ground_contact||distant_backdrop||dist>=36.0)return 0.0;
 return clamp(trodden(p.xz).z,0.0,1.0)*(1.0-smoothstep(24.0,36.0,dist));
}
vec3 meadow_contact_color(vec3 base,vec2 sparse_uv,float foot,float contact){
 // Calculate gradients before the discontinuous atlas/footprint branch,
 // retaining correct source mip footprints along a very narrow trail.
 vec2 dx=dFdx(sparse_uv)*foot,dy=dFdy(sparse_uv)*foot;
 if(contact<.001)return base;
 // Existing source color_2 on both regions is real Sparse Grass; preserve
 // its photographed detail, never a solid line of paint. This is purely
 // optical exposure of the lower turf/soil as grass is pressed down.
 vec3 sparse=textureGrad(color_2,sparse_uv,dx,dy).rgb;
 return mix(base,sparse,contact*.88);
}

// Preserve living source turf chroma/detail and use real lower sparse turf
// predominantly where the original habitat already indicates worn cover.
// Native only option; no global brightness, new tint, noise, decal or mask.
float meadow_contact_live_retention(vec4 w){
 float living=clamp(highland?w.x+w.y*.28:w.x+w.y*.72,0.,1.);
 float worn=clamp(w.z+w.w*.45,0.,1.);
 return smoothstep(.18,.75,living)*(1.-.60*smoothstep(.15,.80,worn));
}
float meadow_contact_leaf_exposure(vec4 w,float contact){
 return contact*mix(.55,.22,meadow_contact_live_retention(w));
}
vec3 meadow_contact_preserve_color(vec3 base,vec2 sparse_uv,float foot,float contact,vec4 w){
 vec2 dx=dFdx(sparse_uv)*foot,dy=dFdy(sparse_uv)*foot;
 if(contact<.001)return base;
 // Actual Sparse Grass photo, no artificial color. Retained original
 // leafy turf dominates living grass even at high real pressure.
 vec3 sparse=textureGrad(color_2,sparse_uv,dx,dy).rgb;
 return mix(base,sparse,meadow_contact_leaf_exposure(w,contact));
}
vec3 meadow_contact_preserve_normal(vec3 prior,vec3 sparse_normal,vec4 w,float contact){
 // Actual sparse source retains real relief. Against leafy grass it is
 // slightly less raised, but actual short-turf normals are substantially
 // flatter: soften the real sparse normal further in living source turf.
 // Retain genuine mapped texture structure, never a homogeneous flat strip.
 float retention=meadow_contact_live_retention(w);
 vec3 compressed=normalize(mix(sparse_normal,vec3(0,0,1),mix(.35,.68,retention)));
 float amount=contact*mix(.74,.52,retention);
 return normalize(mix(prior,compressed,amount));
}
