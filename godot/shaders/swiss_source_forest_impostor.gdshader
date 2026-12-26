shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D source_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D source_object_normal : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float source_alpha_cutoff=0.43;
varying flat vec2 view_cell;
varying flat vec3 source_inverse_x;
varying flat vec3 source_inverse_y;
varying flat vec3 source_inverse_z;
void vertex() {
	vec3 bx=MODEL_MATRIX[0].xyz;
	vec3 by=MODEL_MATRIX[1].xyz;
	vec3 bz=MODEL_MATRIX[2].xyz;
	float sx=max(length(bx),0.001),sy=max(length(by),0.001),sz=max(length(bz),0.001);
	vec3 x=bx/sx,y=by/sy,z=bz/sz;
	// Source object normal uses original tree yaw/metric scale, not the
	// substituted billboard matrix. The far source is real PBR data.
	source_inverse_x=x/sx;
	source_inverse_y=y/sy;
	source_inverse_z=z/sz;
	vec3 center=MODEL_MATRIX[3].xyz+y*sy*0.5;
	vec3 d=CAMERA_POSITION_WORLD-center;
	float planar=length(d.xz);
	vec3 horizontal=planar>0.0001?vec3(d.x,0.0,d.z)/planar:z;
	float elev=clamp(atan(d.y,max(planar,0.0001)),0.0,1.53589);
	float yaw=atan(dot(horizontal,x),dot(horizontal,z));
	float az=mod(floor((yaw+0.392699+6.283185)/0.785398),8.0);
	float degrees_e=elev*57.29578;
	float row=degrees_e<14.0?0.0:(degrees_e<41.5?1.0:(degrees_e<66.5?2.0:3.0));
	view_cell=vec2(az,row);
	vec3 facing=normalize(horizontal*cos(elev)+vec3(0.0,1.0,0.0)*sin(elev));
	vec3 r=normalize(cross(vec3(0.0,1.0,0.0),horizontal));
	vec3 up=normalize(cross(facing,r));
	float vertical=mix(sy,(sx+sz)*0.5,sin(elev)*sin(elev));
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(r*sx,0.0),vec4(up*vertical,0.0),vec4(facing*sz,0.0),vec4(center,1.0));
}
void fragment() {
	vec2 uv=(vec2(clamp(UV.x,0.012,0.988),clamp(UV.y,0.006,0.994))+view_cell)/vec2(8.0,4.0);
	vec4 albedo=texture(source_albedo,uv);
	vec3 n=texture(source_object_normal,uv).rgb*2.0-1.0;
	vec3 world_n=source_inverse_x*n.x+source_inverse_y*n.y+source_inverse_z*n.z;
	if(dot(world_n,world_n)<0.00000001){world_n=source_inverse_y;}
	NORMAL=normalize((VIEW_MATRIX*vec4(world_n,0.0)).xyz);
	ALBEDO=albedo.rgb;
	ALPHA=albedo.a;
	ALPHA_SCISSOR_THRESHOLD=source_alpha_cutoff;
	ROUGHNESS=0.95;
}
