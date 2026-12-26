shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
// Authored weathered zinc/oxidized standing seam, not a copied roof image.
// Oxidized surface is a rough mixture of dielectric patina and metal.
uniform float roof_metalness : hint_range(0,1)=.35;
uniform float roof_roughness : hint_range(0,1)=.82;
uniform vec3 roof_base=vec3(.12,.145,.16);
void fragment(){
 float phase=fract(UV.x/.57);
 float seam=smoothstep(.018,.035,phase)*(1.0-smoothstep(.065,.092,phase));
 float panel=floor(UV.x/.57);
 float age=fract(sin(panel*127.1)*43758.5453)-.5;
 float streak=sin(UV.x*17.09+sin(UV.y*.91)*.7)*.021+sin(UV.y*2.9+UV.x*.17)*.018;
 ALBEDO=roof_base*(1.0+streak+age*.16+seam*.09);
 METALLIC=roof_metalness;SPECULAR=.25;
 ROUGHNESS=clamp(roof_roughness+streak+seam*.025,.76,.92);
 NORMAL_MAP=vec3(.5+seam*.075,.5,1.0);NORMAL_MAP_DEPTH=.35;
}
