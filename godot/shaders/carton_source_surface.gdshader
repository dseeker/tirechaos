shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Exact real CC0 photographed torn paper PBR inputs, art-calibrated UV
// scale; procedural original muted ink adds carton identity, not emission.
uniform sampler2D paper_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D paper_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D paper_roughness : filter_linear_mipmap, repeat_enable;
uniform sampler2D print_ink : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 source_offset=vec2(0.);
uniform bool tape=false;
uniform float ink_variant=0.;
void fragment() {
 vec2 uv=UV2+source_offset;
 vec3 paper=texture(paper_color,uv).rgb;
 float luma=dot(paper,vec3(.2126,.7152,.0722));
 // Muted weathered kraft instead of repeated gold-looking marker boxes.
 paper=mix(paper,vec3(luma),.28)*vec3(.79,.76,.70);
 if(tape){
  // Existing thin tape strip, muted paper-derived surface rather than
  // a bright yellow gold strip. No added geometry or changed thickness.
  paper=mix(paper,vec3(.45,.40,.32),.58);
 }
 vec2 p=(UV-vec2(.13,.13))/vec2(.74,.74);
 float printed=0.;
 if(!tape && COLOR.r>.01 && p.x>=0. && p.x<=1. && p.y>=0. && p.y<=1.){
  vec4 ink=texture(print_ink,p);
  float weather=clamp(.65+.45*luma,.70,.96);
  printed=ink.a*COLOR.r*weather;
  vec3 tone=ink_variant<2.?vec3(.22,.26,.23):vec3(.28,.22,.19);
  paper=mix(paper,paper*tone,printed*.84);
 }
 ALBEDO=paper;
 NORMAL_MAP=texture(paper_normal,uv).rgb;
 NORMAL_MAP_DEPTH=tape?.17:(COLOR.g>.5?.40:.72);
 ROUGHNESS=clamp(texture(paper_roughness,uv).r*.45+.49,.68,.96);
 METALLIC=0.;
 SPECULAR=.22;
}
