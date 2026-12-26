shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D spruce_atlas: source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying flat float source_view;
void vertex() {
	vec3 d=CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz;
	vec3 f=normalize(vec3(d.x,0.0,d.z)+vec3(0.0,0.0,0.00001));
	vec3 r=normalize(cross(vec3(0.0,1.0,0.0),f));
	float yaw=atan(dot(f,normalize(MODEL_MATRIX[0].xyz)),dot(f,normalize(MODEL_MATRIX[2].xyz)));
	source_view=mod(floor((yaw+0.785398+6.283185)/1.570796),4.0);
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(r*length(MODEL_MATRIX[0].xyz),0.0),vec4(0.0,length(MODEL_MATRIX[1].xyz),0.0,0.0),vec4(f*length(MODEL_MATRIX[2].xyz),0.0),MODEL_MATRIX[3]);
	NORMAL=vec3(0.0,0.6,0.8);
}
void fragment() {
	vec4 tex=texture(spruce_atlas,vec2((clamp(UV.x,0.008,0.992)+source_view)*0.25,UV.y));
	ALBEDO=tex.rgb*vec3(1.19,1.20,1.12);
	ALPHA=tex.a; ALPHA_SCISSOR_THRESHOLD=0.39;
	ROUGHNESS=0.95;
	// Distant source-baked foliage silhouettes receive broad neutral daylight.
	NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz,0.55));
}
