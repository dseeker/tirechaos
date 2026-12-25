shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec3 powder_color : source_color=vec3(0.83,0.91,0.98);
void vertex() {
	// Camera-facing particles preserve each simulated instance's scale.
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(
		vec4(INV_VIEW_MATRIX[0].xyz*length(MODEL_MATRIX[0].xyz),0.0),
		vec4(INV_VIEW_MATRIX[1].xyz*length(MODEL_MATRIX[1].xyz),0.0),
		vec4(INV_VIEW_MATRIX[2].xyz*length(MODEL_MATRIX[2].xyz),0.0),
		MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p=(UV-0.5)*2.0;
	float edge=1.0-smoothstep(0.1,1.0,length(p));
	float detail=0.75+0.25*sin(p.x*13.0+sin(p.y*17.0))*cos(p.y*9.0);
	ALBEDO=powder_color;
	ALPHA=edge*detail*0.52*COLOR.a;
}
