shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_burley;
varying vec4 mark;
void vertex(){mark=COLOR;}
void fragment(){
 float across=abs(UV.x*2.0-1.0);
 float edge=1.0-smoothstep(0.70,1.0,across);
 float tread=smoothstep(0.64,0.87,abs(sin(UV.y*42.0+across*6.0)));
 float shoulder=smoothstep(0.38,0.73,across)*(1.0-smoothstep(0.75,0.97,across));
 float strength=mark.a;
 vec3 earth=mark.rgb;
 ALBEDO=earth*(0.62+0.35*shoulder+0.25*tread);
 ROUGHNESS=mix(0.96,0.63,strength);
 ALPHA=edge*strength*(0.73+0.24*tread);
}
