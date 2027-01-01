shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Source photographic corrugated board plus original fictional produce ink.
// Dimensions, wear and flute pitch are art-calibrated. No vertex displacement.
uniform sampler2D paper_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paper_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paper_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D produce_ink : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D handling_ink : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 source_offset=vec2(0.);
uniform int variant=0;
uniform int pattern_seed=0;
uniform float tile_metres=.38;
uniform float flute_pitch_m=.0058;
uniform bool tape=false;
float boxmask(vec2 p,vec2 lo,vec2 hi,float soft){
 vec2 a=smoothstep(lo-vec2(soft),lo+vec2(soft),p);
 vec2 b=1.-smoothstep(hi-vec2(soft),hi+vec2(soft),p);
 return a.x*a.y*b.x*b.y;
}
void fragment(){
 vec2 uv=UV2/max(.001,tile_metres)+source_offset;
 vec3 photo=texture(paper_color,uv).rgb;
 float luma=dot(photo,vec3(.2126,.7152,.0722));
 vec3 kraft=mix(photo,vec3(luma),.27)*vec3(.79,.76,.70);
 float edge=COLOR.g;
 float released=COLOR.a;
 float wear=texture(paper_roughness,uv*.43+vec2(.17,.31)).r;
 float rough=clamp(.65+.26*wear,.68,.94);
 vec3 ink=variant==0?vec3(.028,.075,.039):(variant==1?vec3(.060,.105,.118):(variant==2?vec3(.115,.046,.026):vec3(.046,.064,.035)));
 if(tape){
  // Closed carton uses its original thin adhesive strip. No bright gold.
  kraft=mix(kraft,vec3(.34,.28,.19),.44);
  rough=.78;
 }else if(edge>.5){
  // The actual 3mm board edge: paper liners and alternating open flutes.
  // Fade fine contrast with derivative footprint rather than shimmering.
  float cycles=UV2.x/max(.001,flute_pitch_m);
  float aa=clamp(fwidth(cycles),.01,.5);
  float wave=.5+.27*sin(cycles*6.2831853);
  float flute=1.-smoothstep(.055,.105+aa*.16,abs(UV.y-wave));
  float liner=1.-smoothstep(.105,.18,min(UV.y,1.-UV.y));
  float visibility=1.-smoothstep(.18,.50,aa);
  vec3 core=kraft*vec3(.43,.39,.33);
  kraft=mix(core,kraft*.90,max(liner,mix(.35,flute,visibility)));
  rough=.92;
 }else{
  float border=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
  float rim=1.-smoothstep(.010,.060,border);
  float top=step(.93,COLOR.b);
  float crease=(1.-smoothstep(.004,.012,abs(UV.y-.5)))*top;
  float folded=(1.-smoothstep(.003,.010,abs(UV.x-.08)))+(1.-smoothstep(.003,.010,abs(UV.x-.92)));
  kraft*=1.-rim*(.12+released*.13)-crease*.14-folded*.055;
  // Muted broad fictional producer mark plus small separate care label.
  // Outside faces only: old inside liner isn't printed like timber.
  vec2 print_uv=COLOR.b<.5?vec2(1.-UV.y,UV.x):UV;
  vec2 mark_lo=top>.5?vec2(.12,.18):vec2(.18,.14);
  vec2 mark_hi=top>.5?vec2(.72,.80):vec2(.40,.86);
  vec2 p=(print_uv-mark_lo)/(mark_hi-mark_lo);
  vec4 mark=texture(produce_ink,clamp(p,vec2(0.),vec2(1.)));
  float in_mark=boxmask(print_uv,mark_lo,mark_hi,.006);
  float age=clamp(.68+.27*wear,.68,.95);
  float band=boxmask(print_uv,vec2(.06,.12),vec2(.13,.88),.009)*COLOR.r;
  kraft=mix(kraft,ink,band*.62);
  kraft=mix(kraft,ink,mark.a*in_mark*COLOR.r*age*.92);
  vec2 label_lo=top>.5?vec2(.75,.26):vec2(.63,.18);
  vec2 label_hi=top>.5?vec2(.94,.74):vec2(.84,.82);
  vec2 q=(print_uv-label_lo)/(label_hi-label_lo);
  float label=boxmask(print_uv,label_lo,label_hi,.006)*COLOR.r;
  vec4 handling=texture(handling_ink,clamp(q,vec2(0.),vec2(1.)));
  kraft=mix(kraft,vec3(.54,.50,.40),label*.24);
  kraft=mix(kraft,ink,handling.a*label*.83);
 }
 ALBEDO=max(kraft,vec3(.018));
 NORMAL_MAP=texture(paper_normal,uv).rgb;
 NORMAL_MAP_DEPTH=tape?.14:(edge>.5?.14:.47);
 ROUGHNESS=rough;
 METALLIC=0.;
 SPECULAR=.20;
}
