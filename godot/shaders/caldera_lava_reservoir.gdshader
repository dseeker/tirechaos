shader_type spatial;
render_mode cull_back;
uniform bool physical_units=false;
uniform sampler2D rock_color : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 tire_world=vec3(-10000.);
uniform float tire_clearance=.6;
uniform float lava_clock=0.;
varying vec3 world_p;
varying float actual_visual_depth;
#include "res://shaders/caldera_lava_art.gdshaderinc"
void vertex(){
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 actual_visual_depth=UV2.x;
}
void fragment(){
 vec2 p=world_p.xz;
 // Same conservative selected-tire envelope as the shallow shell. This
 // visual reservoir cannot conceal the physical point of contact.
 if(length(p-tire_world.xz)<tire_clearance+.08)discard;
 float footprint=max(length(dFdx(p)),length(dFdy(p)));
 vec2 q=lava_advected(p,lava_clock*1.3);
 vec2 uv=lava_flow_chart(p,q);
 float skin=lava_noise(q/1.53+vec2(4.5,78.2))*.67+lava_noise(uv/vec2(.73,.38)+vec2(21.3,17.4))*.33;
 float exposed=smoothstep(.33,.68,skin);
 float shore=smoothstep(.019,.130,actual_visual_depth);
 float sdf=(length((p-vec2(50.,0.))/vec2(24.,22.))-1.)*22.;
 vec4 prior=lava_ropy_field(p,sdf,lava_clock,footprint);
 // Partial fill uses a calm exposed liquid skin, not an extra thermal
 // operation. Stable horizontal geometry, subtle travelling normal waves.
 vec4 field=mix(prior,vec4(.34+.59*exposed,.61+.24*skin,.5,0.),shore);
 vec2 ripples=vec2(sin(uv.x*3.1+uv.y*.7-lava_clock*1.4),cos(uv.y*4.3-uv.x*.8+lava_clock*.91));
 float atten=1.-smoothstep(.07,.38,footprint);
 vec3 scan_n=texture(rock_normal,q/2.421).xyz;
 vec3 wave_n=normalize(vec3(ripples*.045*atten,1.))*.5+.5;
 NORMAL_MAP=mix(scan_n,wave_n,shore*.74);
 NORMAL_MAP_DEPTH=.28;
 vec3 scan=texture(rock_color,q/2.421).rgb;
 vec3 prior_stone=mix(scan*1.6,vec3(.043,.039,.037),.46);
 vec3 fluid_stone=mix(scan*.85,vec3(.047,.026,.016),.63);
 ALBEDO=mix(mix(prior_stone,fluid_stone,shore),vec3(.108,.025,.004),field.x*.9);
 // Molten rough skin must not render as a cold polished mirror of sky.
 ROUGHNESS=mix(mix(.81,.37,prior.x),mix(.69,.49,exposed),shore);
 SPECULAR=mix(.24,.065,shore);
 METALLIC=0.;
 EMISSION=lava_liquid_skin(p,lava_clock,footprint,field)*(physical_units?1880.:1.);
}
