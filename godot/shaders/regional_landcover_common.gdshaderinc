uniform sampler2D landcover_weights:filter_linear,repeat_disable;
uniform sampler2D landcover_light_normals:filter_linear,repeat_disable;
uniform bool use_highland_light_field=false;
uniform vec2 landcover_min;
uniform vec2 landcover_span;
uniform vec2 landcover_size;
uniform bool highland=false;
uniform bool irish_opening_atlas=false;
uniform vec2 irish_atlas_size=vec2(1.0);
uniform vec2 irish_opening_origin=vec2(0.0);
uniform vec2 irish_opening_size=vec2(1.0);
uniform vec2 irish_opening_min=vec2(0.0);
uniform vec2 irish_opening_span=vec2(1.0);
uniform vec2 irish_meadow_origin=vec2(0.0);
uniform vec2 irish_meadow_size=vec2(1.0);
uniform vec2 irish_meadow_min=vec2(0.0);
uniform vec2 irish_meadow_span=vec2(1.0);
// Optional additional source mask rects share the existing weight sampler.
uniform bool irish_distance_earth_damping=false;
uniform vec2 irish_mosaic_meadow_origin=vec2(0.0);
uniform vec2 irish_mosaic_opening_origin=vec2(0.0);
uniform vec2 irish_mosaic_tire_anchor=vec2(0.0);
uniform bool irish_mosaic_tire_anchor_valid=false;
uniform bool distant_backdrop=false;
uniform float wind_clock=0.0;
uniform vec4 metric_scale=vec4(1.35,2.0,2.0,1.0);
uniform sampler2D color_0:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D color_1:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D color_2:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D color_3:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D macro_15:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D macro_90:source_color,repeat_enable,filter_linear_mipmap;
varying vec3 world_p;
varying vec3 world_n;
vec2 cover_field_uv(vec3 p){
 vec2 uv=clamp((p.xz-landcover_min)/landcover_span,vec2(0),vec2(1));
 return (uv*(landcover_size-1.0)+.5)/landcover_size;
}
vec4 cover_weights(vec3 p){
 vec4 w;
 if(irish_opening_atlas){
  // Original texture posts remain byte-identical in the padded atlas.
  vec2 u=clamp((p.xz-landcover_min)/landcover_span,vec2(0),vec2(1));
  w=texture(landcover_weights,(u*(landcover_size-1.0)+vec2(1.5))/irish_atlas_size);
  // Inside the whole playable region this is the actual sampled terrain
  // habitat. Outside it, blend naturally back to the original apron over
  // a soft 160m margin. No painted roadway or geometric changes.
  vec2 meadow_max=irish_meadow_min+irish_meadow_span;
  vec2 outside=max(max(irish_meadow_min-p.xz,p.xz-meadow_max),vec2(0.0));
  float meadow_mix=1.0-smoothstep(0.0,160.0,length(outside));
  vec2 meadow_uv=clamp((p.xz-irish_meadow_min)/irish_meadow_span,vec2(0),vec2(1));
  vec4 meadow=texture(landcover_weights,(irish_meadow_origin+meadow_uv*(irish_meadow_size-1.0)+.5)/irish_atlas_size);
  w=mix(w/max(.01,dot(w,vec4(1.0))),meadow/max(.01,dot(meadow,vec4(1.0))),meadow_mix);
  float wet_field=smoothstep(-20.0,-12.0,p.x)*(1.0-smoothstep(135.0,200.0,p.x))*(1.0-smoothstep(95.0,140.0,abs(p.z)));
  if(wet_field>0.0){
   vec2 f=clamp((p.xz-irish_opening_min)/irish_opening_span,vec2(0),vec2(1));
   vec4 local_cover=texture(landcover_weights,(irish_opening_origin+f*(irish_opening_size-1.0)+.5)/irish_atlas_size);
   // Normalize both byte fields independently before their smooth blend.
   w=mix(w/max(.01,dot(w,vec4(1.0))),local_cover/max(.01,dot(local_cover,vec4(1.0))),wet_field);
  }
 }else{
  w=texture(landcover_weights,cover_field_uv(p));
 }
 return w/max(.01,dot(w,vec4(1.0)));
}
// Distance-continuous visual attenuation of periodic exposed-earth
// contrast. The exact source weights remain intact in the atlas. Near
// camera OR actual tire, and actual wet bed/bank, preserve full weights.
// Far source dirt remains irregularly visible, not a painted lane or tint.
vec4 meadow_distance_weights(vec4 w,vec3 p,float camera_distance){
 if(!irish_opening_atlas || !irish_distance_earth_damping)return w;
 float protected_distance=camera_distance;
 if(irish_mosaic_tire_anchor_valid)protected_distance=min(protected_distance,length(p.xz-irish_mosaic_tire_anchor));
 float far_mix=smoothstep(18.0,115.0,protected_distance);
 if(far_mix<=0.0)return w;
 vec2 meadow_max=irish_meadow_min+irish_meadow_span;
 vec2 outside=max(max(irish_meadow_min-p.xz,p.xz-meadow_max),vec2(0.0));
 float coverage=1.0-smoothstep(0.0,160.0,length(outside));
 if(coverage<=0.0)return w;
 vec2 broad_uv=clamp((p.xz-irish_meadow_min)/irish_meadow_span,vec2(0),vec2(1));
 vec4 mosaic=texture(landcover_weights,(irish_mosaic_meadow_origin+broad_uv*(irish_meadow_size-1.0)+.5)/irish_atlas_size);
 float near_mix=smoothstep(-20.0,-12.0,p.x)*(1.0-smoothstep(135.0,200.0,p.x))*(1.0-smoothstep(95.0,140.0,abs(p.z)));
 if(near_mix>0.0){
  vec2 near_uv=clamp((p.xz-irish_opening_min)/irish_opening_span,vec2(0),vec2(1));
  vec4 near_mask=texture(landcover_weights,(irish_mosaic_opening_origin+near_uv*(irish_opening_size-1.0)+.5)/irish_atlas_size);
  mosaic=mix(mosaic,near_mask,near_mix);
 }
 // R comes from the same pure shared nonperiodic turf vigor source.
 // B is actual dry bank/submerged protection. G is explicitly zero.
 float retention=mix(.16,.42,clamp(mosaic.r,0.0,1.0));
 float blend=far_mix*coverage*(1.0-clamp(mosaic.b,0.0,1.0))*(1.0-retention);
 vec2 removed=w.zw*blend;
 float green_sum=w.x+w.y;
 vec2 green_mix=green_sum>.0001?w.xy/green_sum:vec2(.5,.5);
 return vec4(w.xy+green_mix*(removed.x+removed.y),w.zw-removed);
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
// Exterior actual Dingle source relative spectral field. Source mask is
// appended to the same padded weight atlas. Never applies within the
// physical map or the fictional near-apron continuation, even on a
// material accidentally shared with the playable terrain.
uniform bool irish_dingle_macro_active=false;
uniform bool irish_dingle_macro_split=false;
uniform vec2 irish_dingle_macro_origin0=vec2(0.);
uniform vec2 irish_dingle_macro_origin1=vec2(0.);
uniform vec2 irish_dingle_macro_source_center=vec2(0.);
uniform vec2 irish_dingle_macro_world_center=vec2(0.);
uniform vec2 irish_dingle_macro_native_spacing=vec2(1.);
uniform float irish_dingle_macro_transition=1.;
vec3 dingle_exterior_macro_grade(vec3 base,vec3 original,vec3 p,bool web){
 if(!irish_dingle_macro_active || web || !irish_opening_atlas)return original;
 vec2 meadow_max=irish_meadow_min+irish_meadow_span;
 vec2 outside=max(max(irish_meadow_min-p.xz,p.xz-meadow_max),vec2(0.));
 float d=length(outside);
 // The actual scenic geometry uses smoothstep(0,transition,d). Begin
 // only when the real Dingle elevation contributes at least half, rather
 // than requiring a late distance threshold that hides almost every
 // eligible source pixel in the genuine game camera views. No gain change.
 float actual_geometry_weight=smoothstep(0.,irish_dingle_macro_transition,d);
 float fade=smoothstep(.50,.95,actual_geometry_weight);
 if(fade<=0.)return original;
 vec2 q=p.xz-irish_dingle_macro_world_center;
 vec2 source=irish_dingle_macro_source_center-vec2(q.y/irish_dingle_macro_native_spacing.y,q.x/irish_dingle_macro_native_spacing.x);
 if(any(lessThan(source,vec2(0.))) || any(greaterThan(source,vec2(232.,226.))))return original;
 vec2 origin=irish_dingle_macro_origin0;
 if(irish_dingle_macro_split && source.x>116.){source.x-=116.;origin=irish_dingle_macro_origin1;}
 vec4 packed=texture(landcover_weights,(origin+source+.5)/irish_atlas_size);
 float coverage=packed.a*fade;
 if(coverage<=.001)return original;
 vec3 signal=packed.rgb*2.-1.;
 // Actual relative reflectance variation, not pasted RGB/satellite shadow.
 // Valid source replaces the previous periodic macro luminance only;
 // existing metric PBR material and geometric illumination remain intact.
 vec3 c=base*(1.+.45*signal.r)*vec3(1.-.15*signal.g,1.+.18*signal.g,1.-.08*signal.g+.08*signal.b);
 float lum=dot(c,vec3(.2126,.7152,.0722));
 return mix(original,mix(c,vec3(lum),.06),coverage);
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
 // Preserve the actual new green PBR sources rather than applying a
 // whole-screen green tint. Macro scans contribute measured luminance,
 // not brown albedo; maintain neutral renderer brightness calibration.
 if(irish_opening_atlas){vec3 original=mix(c,vec3(lum),web?.10:.06)*(web?.76:1.0);return dingle_exterior_macro_grade(base,original,p,web);}
 // Irish low sunlight irradiance is still too strong in Compatibility;
 // retain neutral existing turf calibration, with no separate far-ring hue.
 if(web){
  vec3 tone=highland?vec3(.91,.93,.97):vec3(.82,.93,.90);
  return mix(c,vec3(lum),highland?.24:.35)*tone*(highland?.94:.76);
 }
 return mix(c,vec3(lum),.18)*(highland?vec3(.96,.98,1.0):vec3(.91,1.0,.94));
}
