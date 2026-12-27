shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Swiss-only measured-bed shallow tarn material review. No physical change.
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
uniform float sky_energy=.65;
uniform vec3 sun_direction=vec3(-.25,.67,-.70);
uniform int impact_count=0;
uniform vec4 impacts[8]; // world x/z, simulation birth time, strength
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
	vec3 source=textureLod(sky_panorama,uv,2.4).rgb;
	float peak=max(max(source.r,source.g),source.b);
	// Preserve source HDR hue while limiting the reflected solar peak,
	// rather than clipping three channels separately into cream-white cells.
	return source*min(1.0,2.8/max(.001,peak))*sky_energy;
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
	float shore=shore_distance(p);
	float bathymetry=texture(bed_depth,UV).r;
	if (shore>1.025 || bathymetry<0.014) {discard;}

	float t=lake_clock;
	vec2 wave_slope=vec2(cos(dot(p,vec2(1.52,.76))-t*1.8),cos(dot(p,vec2(-.27,2.68))+t*2.4))*.025;
	float wind_mod=.70+.30*noise(p*.41+vec2(t*.06,-t*.04));
	wave_slope+=vec2(cos(dot(p,vec2(9.6,4.2))+t*4.8+wind_mod),sin(dot(p,vec2(-5.3,11.0))-t*3.3-wind_mod))*.008;
	wave_slope+=vec2(cos(dot(p,vec2(24.4,-12.1))-t*6.8+wind_mod),sin(dot(p,vec2(13.1,18.3))+t*5.3-wind_mod))*.003;
	float ringfoam=0.0;
	for(int i=0;i<8;i++){
		if(i>=impact_count)break;
		vec4 hit=impacts[i];
		float age=t-hit.z;
		vec2 radial=p-hit.xy;
		float r=length(radial);
		if(age<0.0||age>4.0)continue;
		float delta_r=r-age*2.55;
		float wave_width=.045+age*.070;
		float envelope=exp(-pow(delta_r/wave_width,2.0))*exp(-age*.95)*hit.w;
		float wake=exp(-pow((delta_r+.14)/(.055+age*.08),2.0))*exp(-age*1.35)*hit.w;
		wave_slope+=normalize(radial+vec2(.0001))*(sin(delta_r*31.0)*envelope*.15+sin((delta_r+.14)*23.0)*wake*.068);
		// Local narrow impact rings and a second decaying capillary wake,
		// from the existing genuine recorded water-contact positions only.
		ringfoam=max(ringfoam,(envelope*.23+wake*.065)*exp(-age*.45));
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
	vec2 distortion=normal_v.xy*min(optical_depth*.024,.022);
	vec2 refr_uv=clamp(SCREEN_UV+distortion,vec2(.002),vec2(.998));
	vec3 refr_hit=reconstruct(refr_uv,INV_PROJECTION_MATRIX);
	if(refr_hit.z>VERTEX.z-.015) refr_uv=SCREEN_UV;
	float path=clamp(min(optical_depth,bathymetry/max(cos_theta,.20)),.015,7.0);
	vec3 transmission=exp(-ABSORPTION*path);
	vec3 scene=textureLod(opaque_scene,refr_uv,clamp(path*.45,.0,1.3)).rgb;
	vec3 scatter=vec3(.035,.145,.16);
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
				vec3 reflected=textureLod(opaque_scene,uv,1.5+rough_noise).rgb;
			float pmax=max(max(reflected.r,reflected.g),reflected.b);
			reflected*=min(1.0,2.8/max(.001,pmax));
			reflection=mix(reflection,reflected,boundary*.52);
				break;
			}
			prev_delta=delta;
		}
	}
	float rim=smoothstep(.91,1.012,shore);
	float shoreline=(1.0-smoothstep(.025,.075,bathymetry))*rim*smoothstep(.62,.83,noise(p*15.0+vec2(t*.06,-t*.04)));
	// A shallow bed is not automatically white foam. Limit to the actual
	// wet shoreline perimeter and the genuine physical entry ring.
	float foam=clamp(shoreline*.11+ringfoam,0.0,.34);
	vec3 water=mix(refraction,reflection,fresnel);
	// Small water glints, roughness-driven foam, not white geometric dots.
	float glint=pow(max(0.0,dot(reflected_world,normalize(sun_direction))),180.0);
	water+=vec3(.30,.32,.34)*glint;
	water=mix(water,vec3(.44,.55,.59),foam);
	ALBEDO=water;
	ALPHA=smoothstep(.005,.05,bathymetry)*(1.0-smoothstep(1.00,1.025,shore));
}
