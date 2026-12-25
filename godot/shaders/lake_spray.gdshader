shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform bool mist=false;
uniform vec3 tint : source_color=vec3(.62,.85,.89);
void vertex(){
	if(mist){
		vec3 sc=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
		MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*sc.x,0.0),vec4(INV_VIEW_MATRIX[1].xyz*sc.y,0.0),vec4(INV_VIEW_MATRIX[2].xyz*sc.z,0.0),MODEL_MATRIX[3]);
	}
}
void fragment(){
	float facing=abs(dot(normalize(NORMAL),normalize(VIEW)));
	float fresnel=pow(1.0-facing,3.0);
	ALBEDO=tint;
	ROUGHNESS=mist?.85:.19;
	METALLIC=0.0;
	SPECULAR=.8;
	if(mist){
		float edge=pow(max(0.0,1.0-dot(UV*2.0-1.0,UV*2.0-1.0)),2.0);
		ALPHA=edge*COLOR.a*.42;
	}else{
		ALPHA=COLOR.a*(.46+.47*fresnel);
	}
}
