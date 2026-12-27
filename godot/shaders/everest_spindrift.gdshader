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
float powder_hash(vec2 p) {
 vec3 q=fract(vec3(p.x,p.y,p.x)*0.1031);
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float powder_noise(vec2 p){
 vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(powder_hash(i),powder_hash(i+vec2(1.0,0.0)),f.x),mix(powder_hash(i+vec2(0.0,1.0)),powder_hash(i+vec2(1.0,1.0)),f.x),f.y);
}
float powder_cloud(vec2 p) {
 return .60*powder_noise(p*4.6+vec2(3.1,-.8))+.28*powder_noise(p*11.7+vec2(-8.1,5.3))+.12*powder_noise(p*23.9+vec2(17.2,-4.7));
}
void fragment() {
	vec2 p=(UV-0.5)*2.0;
	float n=powder_cloud(p);
	vec2 irregular=p+vec2(powder_noise(p*3.4+vec2(3.2,2.1)),powder_noise(p*3.4+vec2(-6.8,9.3)))*.20-.10;
	float edge=pow(1.0-smoothstep(.05,1.0,length(irregular)),1.35);
	float detail=mix(.43,1.0,n);
	ALBEDO=powder_color;
	ALPHA=edge*detail*0.54*COLOR.a;
}
