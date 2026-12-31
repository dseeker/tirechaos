shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// A physically motivated screen-space lake: depth buffer supplies refracted
// geometry; Schlick Fresnel, absorption and a local bed-depth map supply the
// optical blend. Reflections ray-march the opaque image with HDRI fallback.
uniform sampler2D opaque_scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D bed_depth : repeat_disable, filter_linear;
uniform sampler2D sky_panorama : source_color, repeat_enable, filter_linear_mipmap;
uniform float water_level=7.6;
uniform vec2 tarn_center=vec2(139.0,-0.6);
uniform vec2 tarn_radii=vec2(10.0,8.5);
uniform float lake_clock=0.0;
uniform bool meadow_water_art=false;
// CPU canonical mask is baked into actual bathymetry for natural-banks review.
uniform bool meadow_natural_banks=false;
uniform float sky_energy=.65;
uniform vec3 sun_direction=vec3(-.25,.67,-.70);
uniform int impact_count=0;
uniform vec4 impacts[8]; // world x/z, simulation birth time, strength
#include "res://shaders/irish_meadow_water_turbidity.gdshaderinc"
varying vec3 world_p;
const float PI_F=3.14159265;
const vec3 ABSORPTION=vec3(1.15,0.33,0.20);

float hash21(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p){vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
vec3 reconstruct(vec2 uv, mat4 inv_proj) {
	float d=texture(scene_depth,uv).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc=vec3(uv*2.0-1.0,d*2.0-1.0);
	#else
		vec3 ndc=vec3(uv*2.0-1.0,d);
	#endif
	vec4 v=inv_proj*vec4(ndc,1.0);
	return v.xyz/max(abs(v.w),0.00001)*sign(v.w);
}
float shore_distance(vec2 p) {
	vec2 rel=(p-tarn_center)/tarn_radii;
	float a=atan(rel.y,rel.x);
	return length(rel)/(1.0+0.07*sin(a*3.0+water_level*0.041)+0.04*cos(a*5.0-0.8));
}
vec3 sky_color(vec3 ray) {
	vec2 uv=vec2(fract(atan(ray.x,-ray.z)/(2.0*PI_F)+1.0),acos(clamp(ray.y,-1.0,1.0))/PI_F);
	// The active calibrated HDR panorama, with Godot's equirectangular orientation. The sky fallback avoids
	// black holes whenever a reflected mountain is outside the camera image.
	return min(textureLod(sky_panorama,uv,1.2).rgb,vec3(40.0))*sky_energy;
}
void vertex() {
	world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;
	float d=max(textureLod(bed_depth,UV,0.0).r,0.0);
	float mask=smoothstep(0.02,0.4,d);
	float wave=0.014*sin(world_p.x*1.52+world_p.z*.76-lake_clock*1.8)
		+0.009*sin(world_p.z*2.68-world_p.x*.27+lake_clock*2.4);
	VERTEX.y+=wave*mask;
}
void fragment() {
	vec2 p=world_p.xz;
	float shore=meadow_natural_banks?0.0:shore_distance(p);
	float bathymetry=texture(bed_depth,UV).r;
	if (shore>1.025 || bathymetry<0.014) {discard;}

	float t=lake_clock;
	vec2 wave_slope=vec2(cos(dot(p,vec2(1.52,.76))-t*1.8),cos(dot(p,vec2(-.27,2.68))+t*2.4))*.025;
	wave_slope+=vec2(cos(dot(p,vec2(9.6,4.2))+t*4.8),sin(dot(p,vec2(-5.3,11.0))-t*3.3))*.014;
	wave_slope+=vec2(cos(dot(p,vec2(24.4,-12.1))-t*6.8),sin(dot(p,vec2(13.1,18.3))+t*5.3))*.007;
	if(meadow_turbidity_review)wave_slope=meadow_wave_slope(p,t,false);
	float ringfoam=0.0;
	for(int i=0;i<8;i++){
		if(i>=impact_count)break;
		vec4 hit=impacts[i];
		float age=t-hit.z;
		vec2 radial=p-hit.xy;
		float r=length(radial);
		float envelope=exp(-pow((r-age*2.9)/(.25+age*.5),2.0))*exp(-age*.90)*hit.w;
		if(meadow_water_art){
			// Actual contact record creates a traveling normal wave, not a bright
			// target painted on the water. Subtle refraction irregularity and
			// a short-lived aerated splash center leave downstream ripples.
			float az=atan(radial.y,radial.x);
			float rr=r+.034*sin(az*5.0+age*2.3)+.018*sin(az*9.0-age*1.7);
			float front=rr-age*2.9;
			float swell=exp(-pow(front/(.24+age*.48),2.0))*exp(-age*.90)*hit.w;
			float breakup=mix(.72,1.0,noise(p*5.2+vec2(age*.15,-age*.12)));
			wave_slope+=normalize(radial+vec2(.0001))*sin(front*14.0)*swell*.20*breakup;
			float aerated=exp(-r*r/((.16+age*.32)*(.16+age*.32)))*exp(-age*5.0)*hit.w;
			float broken_crest=swell*max(0.0,sin(front*14.0))*.15*exp(-age*2.8)*breakup;
			ringfoam=max(ringfoam,aerated*.55+broken_crest);
		}else{
			wave_slope+=normalize(radial+vec2(.0001))*sin((r-age*2.9)*14.0)*envelope*.26;
			ringfoam=max(ringfoam, envelope*(.42+.58*sin(r*18.0-age*7.0))*exp(-age*.45));
		}
	}
	float rough_noise=noise(p*3.2);
	vec3 normal_w=normalize(vec3(wave_slope.x,1.0,wave_slope.y));
	vec3 normal_v=normalize((VIEW_MATRIX*vec4(normal_w,0.0)).xyz);
	vec3 camera_ray=normalize(VERTEX);
	float cos_theta=clamp(dot(normal_v,-camera_ray),0.0,1.0);
	float fresnel=.02037+(1.0-.02037)*pow(1.0-cos_theta,5.0);

	// Depth separation uses view coordinates reconstructed from the nonlinear
	// reversed-Z buffer; prevent refracted foreground tires/rocks from bleeding.
	vec3 behind=reconstruct(SCREEN_UV,INV_PROJECTION_MATRIX);
	float optical_depth=max(0.0,VERTEX.z-behind.z);
	vec3 flat_v=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
	vec2 distortion=(normal_v-flat_v).xy*min(bathymetry/max(cos_theta,.22)*.055,.035);
	vec2 refr_uv=clamp(SCREEN_UV+distortion,vec2(.002),vec2(.998));
	vec3 refr_hit=reconstruct(refr_uv,INV_PROJECTION_MATRIX);
	vec3 hit_world=(INV_VIEW_MATRIX*vec4(refr_hit,1.0)).xyz;
	vec3 behind_world=(INV_VIEW_MATRIX*vec4(behind,1.0)).xyz;
	bool actual_bed=behind.z<VERTEX.z-.001 && behind_world.y<=water_level+.035;
	if(refr_hit.z>VERTEX.z-.001 || hit_world.y>water_level+.035 || abs(refr_hit.z-behind.z)>max(.16,bathymetry*2.0)) refr_uv=SCREEN_UV;
	float path=clamp(min(optical_depth,bathymetry/max(cos_theta,.20)),.015,7.0);
	// Actual shallow bathymetry is the optical water column. In the Irish
	// meadow, suspended organic sediment makes the pond read as dark water
	// rather than grass with a faint specular overlay; keep real Fresnel.
	if(meadow_water_art) path=clamp(bathymetry/max(cos_theta,.25),.015,7.0);
	vec3 absorption=meadow_turbidity_review?MEADOW_POND_EXTINCTION:vec3(1.35,1.90,2.60);
	vec3 transmission=exp(-absorption*path);
	vec3 scene=actual_bed?textureLod(opaque_scene,refr_uv,meadow_turbidity_review?clamp(path*1.35,.0,1.35):clamp(path*.45,.0,.65)).rgb:vec3(0.);
	vec3 scatter=meadow_turbidity_review?MEADOW_POND_SCATTER:vec3(.030,.042,.022);
	vec3 refraction=scene*transmission+scatter*(1.0-transmission);

	vec3 refl=normalize(reflect(camera_ray,normal_v));
	vec3 reflected_world=normalize((INV_VIEW_MATRIX*vec4(refl,0.0)).xyz);
	vec3 reflection=sky_color(reflected_world);
	// Limited screen-space ray reflection: regular exponential strides and
	// reject submerged terrain. Fall back gracefully at screen boundaries.
	if(reflected_world.y>-.025){
		float max_dist=40.0;
		float prev_delta=-1.0;
		for(int j=0;j<13;j++){
			float f=float(j+1)/13.0;
			float stride=.18+max_dist*f*f;
			vec3 sample_p=VERTEX+refl*stride+normal_v*.05;
			vec4 proj=PROJECTION_MATRIX*vec4(sample_p,1.0);
			if(proj.w<=0.0)break;
			vec2 uv=proj.xy/proj.w*.5+.5;
			if(any(lessThan(uv,vec2(.003)))||any(greaterThan(uv,vec2(.997))))break;
			vec3 target=reconstruct(uv,INV_PROJECTION_MATRIX);
			float delta=target.z-sample_p.z;
			vec3 target_world=(INV_VIEW_MATRIX*vec4(target,1.0)).xyz;
			if(delta>0.0 && prev_delta<0.0 && delta<max(.32,stride*.20) && target_world.y>water_level+.06){
				float boundary=smoothstep(0.0,.07,min(min(uv.x,1.0-uv.x),min(uv.y,1.0-uv.y)));
				reflection=mix(reflection,textureLod(opaque_scene,uv,.75+rough_noise).rgb,boundary*.9);
				break;
			}
			prev_delta=delta;
		}
	}
	float shoreline=(1.0-smoothstep(.04,.18,bathymetry))*smoothstep(.40,.68,noise(p*6.5+vec2(t*.06,-t*.04)));
	// Quiet inland ponds do not carry a persistent bright surf ring.
	// Actual tire contact waves keep their source-driven foam.
	float foam=meadow_water_art?clamp(shoreline*.035+ringfoam*.32*mix(.38,1.0,noise(p*7.1+vec2(t*.3,-t*.16))),0.0,.84):clamp(shoreline*.75+ringfoam*.9,0.0,.9);
	vec3 water=mix(refraction,reflection,fresnel);
	// Small water glints, roughness-driven foam, not white geometric dots.
	float glint=pow(max(0.0,dot(reflected_world,normalize(sun_direction))),meadow_turbidity_review?95.:160.0);
	water+=vec3(.42,.52,.56)*glint*(meadow_water_art?.45:1.0);
	float opacity=actual_bed?1.0:clamp(1.0-(1.0-fresnel)*dot(transmission,vec3(.2126,.7152,.0722)),.02,1.0);
	if(!actual_bed)water/=max(opacity,.02);
	water=mix(water,vec3(.62,.72,.74),foam);
	ALBEDO=water;
	ALPHA=smoothstep(.005,.05,bathymetry)*(1.0-smoothstep(1.00,1.025,shore))*mix(opacity,1.0,foam);
}
