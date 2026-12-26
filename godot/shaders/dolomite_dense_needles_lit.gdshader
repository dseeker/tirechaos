shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, alpha_to_coverage;
#include "res://shaders/dolomite_forest_lighting.gdshaderinc"
uniform sampler2D needle_color : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D needle_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform bool has_normal=true;
uniform float local_bounce : hint_range(0.0,0.25)=0.065;
uniform float alpha_cutoff : hint_range(0.25,0.55)=0.42;
uniform float tree_height=20.;
varying vec3 crown_normal_view;
varying float crown_occlusion;
void vertex(){
	// Real source foliage card normals describe the card plane. Approximate
	// the needle volume with a blended outward crown normal (local stem axis)
	// so a whole branch is not black simply because its card faces away.
	vec3 crown = normalize(vec3(VERTEX.x, max(length(VERTEX.xz)*0.45,0.30),VERTEX.z));
	crown_normal_view=normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(crown,0.0)).xyz);
	// Approximate unresolved internal foliage occlusion from actual local
	// crown radius and source height; tips receive more indirect light
	// than dense branch roots. Same source geometry/UVs throughout.
	float edge=smoothstep(.35,3.4,length(VERTEX.xz));
	float upper=smoothstep(.28,.92,VERTEX.y/max(tree_height,.01));
	crown_occlusion=mix(.64,.98,max(edge,upper*.65));
}
void fragment(){
	vec4 leaf=texture(needle_color,UV);
	vec3 reflectance=forest_reflectance(leaf.rgb,COLOR.rgb,OUTPUT_IS_SRGB);
	ALBEDO=forest_target(reflectance,OUTPUT_IS_SRGB);
	ALPHA=leaf.a;
	vec2 texcoord=UV*vec2(textureSize(needle_color,0));
	float footprint=max(length(dFdx(texcoord)),length(dFdy(texcoord)));
	// Actual alpha-test-coverage-preserving mips remain the main solution;
	// tiny bounded threshold adjustment reduces disappearing fine needles.
	ALPHA_SCISSOR_THRESHOLD=alpha_cutoff-0.045*smoothstep(2.0,12.0,footprint);
	ALPHA_ANTIALIASING_EDGE=0.24;
	ALPHA_TEXTURE_COORDINATE=texcoord;
	NORMAL=normalize(mix(NORMAL,crown_normal_view,0.43));
	if(has_normal){
		NORMAL_MAP=texture(needle_normal,UV).rgb;
		NORMAL_MAP_DEPTH=0.44;
	}
	ROUGHNESS=0.91;SPECULAR=0.0;METALLIC=0.0;
	// Small material-local approximation for unresolved forest skylight.
	// Does not replace actual shadow response or edit global illumination.
	AO=crown_occlusion;AO_LIGHT_AFFECT=.22;
	EMISSION=forest_target(reflectance*local_bounce*crown_occlusion,OUTPUT_IS_SRGB);
}
void light(){
	float ndotl=dot(NORMAL,LIGHT);
	float forward=pow(max(dot(-LIGHT,VIEW),0.),2.0);
	DIFFUSE_LIGHT += forest_scatter(ndotl,forward)*(.72+.28*crown_occlusion)*ATTENUATION*LIGHT_COLOR/PI;
}
