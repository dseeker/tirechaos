shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, alpha_to_coverage;
#include "res://shaders/dolomite_forest_lighting.gdshaderinc"
uniform sampler2D source_atlas:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform float local_bounce : hint_range(0.0,0.25)=0.052;
uniform float alpha_cutoff : hint_range(0.25,0.55)=0.40;
varying flat float source_view;
varying vec3 crown_right_view;
varying vec3 crown_front_view;
varying vec3 crown_up_view;
varying float crown_occlusion;
void vertex(){
	vec3 d=CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz;
	vec3 f=normalize(vec3(d.x,0.,d.z)+vec3(0.,0.,.00001));
	vec3 r=normalize(cross(vec3(0.,1.,0.),f));
	vec3 ax=MODEL_MATRIX[0].xyz/max(length(MODEL_MATRIX[0].xyz),.00001);
	vec3 az=MODEL_MATRIX[2].xyz/max(length(MODEL_MATRIX[2].xyz),.00001);
	float yaw=atan(dot(f,ax),dot(f,az));
	source_view=mod(floor((yaw+.785398+6.283185)/1.570796),4.);
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(r*length(MODEL_MATRIX[0].xyz),0.),vec4(0.,length(MODEL_MATRIX[1].xyz),0.,0.),vec4(f*length(MODEL_MATRIX[2].xyz),0.),MODEL_MATRIX[3]);
	NORMAL=vec3(0.,.6,.8);
	crown_right_view=(VIEW_MATRIX*vec4(r,0.)).xyz;
	crown_front_view=(VIEW_MATRIX*vec4(f,0.)).xyz;
	crown_up_view=(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz;
	crown_occlusion=mix(.74,.96,1.-UV.y);
}
void fragment(){
	vec2 atlas_size=vec2(textureSize(source_atlas,0));
	// Keep four authored azimuths and genuine source alpha silhouettes.
	// Bound derivatives to prevent inter-view column mip bleed when tiny.
	vec2 tile_coord=vec2((clamp(UV.x,.008,.992)+source_view)*.25,UV.y);
	vec2 dx=dFdx(tile_coord),dy=dFdy(tile_coord);
	float footprint=max(length(dx*atlas_size),length(dy*atlas_size));
	float bound=min(1.,48./max(footprint,0.0001));
	vec4 tex=textureGrad(source_atlas,tile_coord,dx*bound,dy*bound);
	vec3 reflectance=forest_reflectance(tex.rgb,COLOR.rgb,OUTPUT_IS_SRGB);
	ALBEDO=forest_target(reflectance,OUTPUT_IS_SRGB);
	ALPHA=tex.a;
	ALPHA_SCISSOR_THRESHOLD=alpha_cutoff-0.05*smoothstep(3.,16.,footprint);
	ALPHA_ANTIALIASING_EDGE=0.24;
	ALPHA_TEXTURE_COORDINATE=tile_coord*atlas_size;
	ROUGHNESS=0.95;SPECULAR=0.;METALLIC=0.;
	// A rounded outward crown rather than a flat camera-facing sheet.
	// Actual card geometry/source silhouettes and physical trees unchanged.
	float x=clamp(2.*UV.x-1.,-.91,.91);
	NORMAL=normalize(crown_right_view*x+crown_front_view*sqrt(max(.08,1.-x*x))+crown_up_view*.36);
	float interior=mix(.72,1.0,abs(2.*UV.x-1.));
	AO=crown_occlusion*interior;AO_LIGHT_AFFECT=.18;
	EMISSION=forest_target(reflectance*local_bounce*crown_occlusion*interior,OUTPUT_IS_SRGB);
}
void light(){
	float ndotl=dot(NORMAL,LIGHT);
	float forward=pow(max(dot(-LIGHT,VIEW),0.),2.0);
	DIFFUSE_LIGHT += forest_scatter(ndotl,forward)*(.72+.28*crown_occlusion)*ATTENUATION*LIGHT_COLOR/PI;
}
