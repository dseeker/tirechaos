shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D leaf_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D short_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D short_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D short_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 editable_min = vec2(-12.0,-25.0);
uniform vec2 editable_max = vec2(54.0,25.0);
varying vec3 world_p;
varying vec3 world_n;
float hash21(vec2 p) {
	p=fract(p*vec2(123.34,345.45));
	p+=dot(p,p+34.345);
	return fract(p.x*p.y);
}
float patch_noise(vec2 p) {
	vec2 i=floor(p);vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),f.x),mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0,1.0)),f.x),f.y);
}
void vertex() {
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec2 p=world_p.xz;
	float broad=patch_noise(p*0.075);
	float mids=patch_noise(p*0.20+vec2(13.1,7.8));
	float sward=smoothstep(0.32,0.74,broad*0.72+mids*0.28);
	float worn=smoothstep(0.66,0.88,patch_noise(p*0.12+vec2(6.7,21.4)));
	float slope=1.0-clamp(abs(normalize(world_n).y),0.0,1.0);
	vec2 edge=min(p-editable_min,editable_max-p);
	float edge_distance=min(edge.x,edge.y);
	// A subtle worn survey strip at the original 66x50m sandbox edge
	// visually marks where editable collision ends. No obstacle or decal wall.
	float edge_mark=1.0-smoothstep(0.15,0.9,abs(edge_distance));
	float far_weight=smoothstep(2.0,85.0,-edge_distance);
	worn=clamp(worn*0.55+slope*0.65+edge_mark*0.45,0.0,0.85);
	vec2 leaf_uv=p/3.2;
	vec2 short_uv=p/1.65;
	vec2 path_uv=p/3.85;
	vec3 leaf=texture(leaf_color,leaf_uv).rgb;
	vec3 short_g=texture(short_color,short_uv).rgb;
	vec3 path=texture(path_color,path_uv).rgb;
	vec3 color=mix(mix(leaf,short_g,sward),path,worn);
	color*=mix(0.90,1.08,broad);
	color=mix(color,color*vec3(0.85,0.94,1.0),far_weight*0.36);
	vec3 normal_a=texture(leaf_normal,leaf_uv).rgb*2.0-1.0;
	vec3 normal_b=texture(short_normal,short_uv).rgb*2.0-1.0;
	vec3 normal_c=texture(path_normal,path_uv).rgb*2.0-1.0;
	NORMAL_MAP=normalize(mix(mix(normal_a,normal_b,sward),normal_c,worn))*0.5+0.5;
	NORMAL_MAP_DEPTH=1.0;
	ALBEDO=color;
	ROUGHNESS=mix(mix(texture(leaf_roughness,leaf_uv).r,texture(short_roughness,short_uv).r,sward),texture(path_roughness,path_uv).r,worn);
	METALLIC=0.0;
}
