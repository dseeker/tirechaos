shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform vec3 compressed_snow : source_color=vec3(0.55,0.70,0.79);
uniform float strength=0.7;
void fragment() {
	vec2 p=(UV-0.5)*2.0;
	float edge=1.0-smoothstep(0.68,1.0,length(p));
	float groove=0.7+0.3*sin(p.y*38.0+sin(p.x*19.0));
	ALBEDO=compressed_snow;
	ROUGHNESS=0.96;
	ALPHA=edge*strength*groove;
}
