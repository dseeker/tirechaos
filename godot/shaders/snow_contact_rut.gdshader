shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_burley;
uniform sampler2D powder_map : source_color, repeat_enable, filter_linear_mipmap;
varying vec4 mark;
void vertex(){mark=COLOR;}
void fragment(){
 float across=abs(UV.x*2.0-1.0);
 float edge=1.0-smoothstep(.55,1.0,across);
 float shoulder=smoothstep(.40,.63,across)*(1.0-smoothstep(.69,.97,across));
 float tread=smoothstep(.58,.93,abs(sin(UV.y*42.0+across*7.0)));
 float compact=mark.r; float ice=mark.g;
 vec3 tex=texture(powder_map,UV*vec2(1.3,1.8)).rgb;
 // Compressed snow is a neutral blue-grey shadow, not a luminous cyan
 // decal. Bright ridges fade softly into untouched powder.
 vec3 trough=mix(vec3(.44,.49,.54),vec3(.17,.22,.28),compact);
 vec3 snow=mix(trough,vec3(.60,.66,.72),shoulder*.55);
 snow*=mix(.78,1.03,tex.r)*mix(.90,1.01,tread);
 ALBEDO=mix(snow,vec3(.48,.58,.67)*mix(.95,1.01,tread),ice);
 ROUGHNESS=mix(mix(.91,.70,compact),.30,ice);
 SPECULAR=mix(.18,.42,ice);
 float ends=smoothstep(0.0,.18,UV2.y)*(1.0-smoothstep(.82,1.0,UV2.y));
 ALPHA=edge*mix(.36,.72,compact)*mix(1.0,.43,ice)*ends;
}
