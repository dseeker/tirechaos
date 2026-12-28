shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Isolated visual prototype: does not replace the live rubber/deformation shader.
uniform sampler2D tread_atlas:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D side_atlas:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D scan_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D scan_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D scan_arm:filter_linear_mipmap_anisotropic,repeat_enable;
// Isolated first material review. The photographed PBR patch keeps its
// approximate source metric across tire classes instead of fixed repeats.
uniform bool source_art_v1=false;
uniform bool source_art_v2=false;
uniform vec4 source_art_profile=vec4(.9,.7,-1.,0.);
uniform sampler2D photo_residual:filter_linear,repeat_enable;
uniform sampler2D class_photo_residual:filter_linear,repeat_enable;
// Separate actual uncalibrated heavy-truck exterior sidewall photo residual.
uniform sampler2D truck_sidewall_photo:filter_linear,repeat_enable;
uniform bool truck_sidewall_photo_enabled=false;
// Independent actual class-relevant road tire crown rubber photos, not PBR.
uniform sampler2D road_tread_photo:filter_linear,repeat_enable;
uniform int road_photo_row=-1;
// Independent source-specific crown/sidewall residuals (data, not PBR).
uniform sampler2D pair_observed_rubber:filter_linear,repeat_enable;
uniform bool pair_observed_enabled=false;
uniform int pair_tread_row=-1;
uniform float pair_tread_atlas_height=512.;
uniform vec3 pair_observed_settings=vec3(0.);
uniform vec3 pair_mold_gains=vec3(0.);
const vec2 SCAN_METRES=vec2(.2258,.0551);

uniform float radius=0.4;
uniform float bead_radius=0.25;
uniform float width=0.25;
uniform int look_index=0;
uniform float compound_roughness=0.72;
uniform vec3 compound_albedo=vec3(0.026,0.025,0.024);
uniform vec4 contact_patch_a=vec4(0.0,-1.0,0.0,0.0);
uniform vec4 contact_patch_b=vec4(0.0,-1.0,0.0,0.0);
uniform vec3 contact_point_a=vec3(0.0,-0.4,0.0);
uniform vec3 contact_point_b=vec3(0.0,-0.4,0.0);
uniform vec3 contact_registration=vec3(0.0);
uniform sampler2D soil_sectors:filter_linear,repeat_enable;
uniform bool tire_scan_enabled=false;
uniform sampler2D tire_scan_color:source_color;
uniform sampler2D tire_scan_normal:hint_normal;
uniform sampler2D tire_scan_arm;
varying vec3 tire_pos;
varying vec3 part;
varying vec3 azimuth_view;
vec2 look_uv(float u,float v) {
	return vec2(fract(u),(float(look_index)*256.0+8.0+clamp(v,0.0,1.0)*240.0)/3840.0);
}
vec2 rubber_uv(float u,float v) {
	return vec2(fract(u),(1536.0+12.0+fract(v)*488.0)/2048.0);
}
// Periodic, deterministic material-space phase offsets. The source PBR
// is translated only (no scale change or generated replacement), and all
// source channels share exactly the same stochastic weighted footprint.
vec2 source_phase(vec2 cell,float around) {
	vec2 wrapped=vec2(mod(cell.x,around),cell.y)+float(look_index)*23.17;
	return fract(sin(vec2(dot(wrapped,vec2(127.1,311.7)),dot(wrapped,vec2(269.5,183.3))))*43758.5453);
}
vec3 patch_displacement(vec3 p,vec4 patch,vec3 point) {
	float squash=patch.w;
	if (abs(squash)<0.00001) { return vec3(0.0); }
	vec3 n=normalize(patch.xyz);
	float radial=length(p.xy);
	float radial_point=length(point.xy);
	float support=radius*length(n.xy)+width*0.51*abs(n.z);
	float along=dot(p,n);
	float depth=along/max(support,0.001);
	float spot=smoothstep(0.30,0.93,depth);
	if (radial_point>radius*0.32 && radial>0.001) {
		float alignment=dot(normalize(p.xy),normalize(point.xy));
		spot*=smoothstep(-0.15,0.70,alignment);
	}
	float bead=smoothstep(bead_radius,bead_radius+(radius-bead_radius)*0.45,radial);
	float axial_bias=clamp(point.z/max(width*0.5,0.0001),-1.0,1.0);
	// Flatten the radial column's outer envelope, so the hollow liner
	// follows the tread and cannot collapse onto its exterior surface.
	float envelope=radial>0.001 ? dot(p.xy/radial*radius,n.xy)+p.z*n.z : along;
	float flatten=(squash>0.0) ? max(0.0,envelope-support*(1.0-squash))*spot*bead*(1.0-0.40*abs(n.z)) : 0.0;
	vec3 result=-n*flatten;
	if (squash<0.0) { result+=n*(-squash*support*spot*bead); }
	float comp=max(0.0,squash);
	float axial_gain=comp*0.92*spot*bead*(1.0-abs(n.z));
	result.z+=p.z*axial_gain*(1.0+axial_bias*0.48*sign(p.z));
	vec3 t=vec3(-n.y,n.x,0.0);
	if (dot(t,t)>0.05) {
		t=normalize(t);
		float shoulder=smoothstep(0.12,0.52,abs(dot(p,t))/radius);
		result+=t*dot(p,t)*comp*0.18*spot*bead*shoulder;
	}
	return result;
}
vec3 carcass_deform(vec3 p) {
	return p+patch_displacement(p,contact_patch_a,contact_point_a)+patch_displacement(p,contact_patch_b,contact_point_b);
}

// Explicit opt-in WIP cosmetics: 30 original masks, 2 premium per class.
uniform bool livery_neutral=false;
uniform int livery_index=-1;
uniform vec3 livery_primary=vec3(.20,.04,.03);
uniform vec3 livery_secondary=vec3(.55,.35,.08);
uniform vec3 livery_ink=vec3(.65,.66,.68);
uniform sampler2D livery_masks:filter_linear_mipmap,repeat_disable;
uniform float thermal_char=0.0;
uniform float thermal_heat=0.0;
void vertex() {
	tire_pos=VERTEX;
	part=COLOR.rgb;
	azimuth_view=normalize((MODELVIEW_MATRIX*vec4(-VERTEX.y,VERTEX.x,0,0)).xyz);
	if ((abs(contact_patch_a.w)+abs(contact_patch_b.w)>0.00001)) {
		// Differentiate the deformed surface along two local tangent vectors.
		// Without this, strong squash still lights like an undeformed torus.
		vec3 n=normalize(NORMAL);
		vec3 u=normalize(cross(n,abs(n.z)<0.85?vec3(0.0,0.0,1.0):vec3(0.0,1.0,0.0)));
		vec3 v=cross(n,u);
		float e=max(radius*0.001,0.0001);
		vec3 base=carcass_deform(VERTEX);
		vec3 du=carcass_deform(VERTEX+u*e)-base;
		vec3 dv=carcass_deform(VERTEX+v*e)-base;
		vec3 deformed_normal=cross(du,dv);
		if (dot(deformed_normal,deformed_normal)>1e-16) { NORMAL=normalize(deformed_normal); }
		VERTEX=base+contact_registration;
	}
	// Small read-only gravity sag and hot blisters; not physical melting.
	if (thermal_char>.62) {
		vec3 gravity_local=normalize(transpose(mat3(MODEL_MATRIX))*vec3(0.0,-1.0,0.0));
		float sag=smoothstep(.62,1.0,thermal_char)*smoothstep(.0,.85,dot(normalize(VERTEX),gravity_local));
		VERTEX+=gravity_local*radius*sag*.075;
	}
}
void fragment() {
	float theta=atan(tire_pos.y,tire_pos.x);
	float u=fract(theta/6.28318530718);
	float v=tire_pos.z/width+0.5;
	float radial=(length(tire_pos.xy)-bead_radius)/max(radius-bead_radius,0.001);
	float front=step(0.0,tire_pos.z);
	vec2 tread_uv=pair_tread_row>=0?vec2(fract(u),(float(pair_tread_row)*256.+8.+clamp(v,0.,1.)*240.)/pair_tread_atlas_height):look_uv(u,v);
	vec2 side_uv=look_uv(mix(1.0-u,u,front),radial);
	vec4 tread=texture(tread_atlas,tread_uv);
	vec4 side=texture(side_atlas,side_uv);
	vec2 micro=rubber_uv(u*4.0+radial*.27,v*2.7+radial);
	vec3 rgb=texture(scan_color,micro).rgb;
	vec3 arm=texture(scan_arm,micro).rgb;
	vec2 micro_n=texture(scan_normal,micro).rg*2.0-1.0;
	float crown=clamp(part.r,0.0,1.0);
	float liner=clamp(part.b,0.0,1.0);
	float photo=0.0;
	if (source_art_v1) {
		// Integral azimuth repeats avoid a seam; small rounding of the
		// measured source metric is preferable to a stretched rubber patch.
		float outer_repeats=max(1.,round(6.2831853*radius/SCAN_METRES.x));
		float side_repeats=max(1.,round(3.14159265*(radius+bead_radius)/SCAN_METRES.x));
		vec2 crown_p=vec2(u*outer_repeats,tire_pos.z/SCAN_METRES.y);
		vec2 side_p=vec2(mix(1.-u,u,front)*side_repeats,(length(tire_pos.xy)-bead_radius)/SCAN_METRES.y);
		vec2 c_uv=rubber_uv(crown_p.x,crown_p.y);
		vec2 s_uv=rubber_uv(side_p.x,side_p.y);
		vec2 dx_c=dFdx(crown_p)*vec2(1.,488./2048.);
		vec2 dy_c=dFdy(crown_p)*vec2(1.,488./2048.);
		vec2 dx_s=dFdx(side_p)*vec2(1.,488./2048.);
		vec2 dy_s=dFdy(side_p)*vec2(1.,488./2048.);
		vec3 side_rgb=textureGrad(scan_color,s_uv,dx_s,dy_s).rgb;
		vec3 side_arm=textureGrad(scan_arm,s_uv,dx_s,dy_s).rgb;
		vec2 normal_s=textureGrad(scan_normal,s_uv,dx_s,dy_s).rg*2.-1.;
		if(source_art_v2 && crown<.94){
			// Remove conspicuous concentric repetition on giant sidewalls. Four
			// neighbouring phase translations at fixed source metric, smoothly
			// weighted. Wrap the azimuth lattice so the tire seam still closes.
			float around=max(1.,floor(side_repeats/.85));
			vec2 lattice=vec2(side_p.x*around/side_repeats,side_p.y/.85);
			vec2 cell=floor(lattice);
			vec2 t=smoothstep(vec2(0.),vec2(1.),fract(lattice));
			vec4 w=vec4((1.-t.x)*(1.-t.y),t.x*(1.-t.y),(1.-t.x)*t.y,t.x*t.y);
			vec2 p0=side_p+source_phase(cell,around);
			vec2 p1=side_p+source_phase(cell+vec2(1.,0.),around);
			vec2 p2=side_p+source_phase(cell+vec2(0.,1.),around);
			vec2 p3=side_p+source_phase(cell+vec2(1.,1.),around);
			vec2 q0=rubber_uv(p0.x,p0.y),q1=rubber_uv(p1.x,p1.y);
			vec2 q2=rubber_uv(p2.x,p2.y),q3=rubber_uv(p3.x,p3.y);
			vec3 ar=textureGrad(scan_color,q0,dx_s,dy_s).rgb*w.x+textureGrad(scan_color,q1,dx_s,dy_s).rgb*w.y+textureGrad(scan_color,q2,dx_s,dy_s).rgb*w.z+textureGrad(scan_color,q3,dx_s,dy_s).rgb*w.w;
			vec3 aa=textureGrad(scan_arm,q0,dx_s,dy_s).rgb*w.x+textureGrad(scan_arm,q1,dx_s,dy_s).rgb*w.y+textureGrad(scan_arm,q2,dx_s,dy_s).rgb*w.z+textureGrad(scan_arm,q3,dx_s,dy_s).rgb*w.w;
			vec2 an=(textureGrad(scan_normal,q0,dx_s,dy_s).rg*w.x+textureGrad(scan_normal,q1,dx_s,dy_s).rg*w.y+textureGrad(scan_normal,q2,dx_s,dy_s).rg*w.z+textureGrad(scan_normal,q3,dx_s,dy_s).rg*w.w)*2.-1.;
			float amount=1.-smoothstep(.72,.94,crown);
			side_rgb=mix(side_rgb,ar,amount);
			side_arm=mix(side_arm,aa,amount);
			normal_s=mix(normal_s,an,amount);
		}
		if(source_art_v2){
			// The actual macro isolation showed repeated source color/ARM,
			// not source normals or sidewall tessellation, caused the visible
			// residual bands on giant haulage rubber. The worn car source is
			// less reliable for their metre-scale sidewalls. Retain at least
			// 35% of its measured local variation at the same source metric;
			// the exact crop medians anchor only those broad sidewall channels.
			// Neither geometric normals, source normals, authored molds, nor
			// the actual crown PBR are flattened or modified.
			float observed_gain=1.-.65*smoothstep(.70,1.35,radius);
			side_rgb=mix(vec3(.00182116,.00151763,.00121411),side_rgb,observed_gain);
			side_arm=mix(vec3(.99215686,.77647059,.00392157),side_arm,observed_gain);
		}
		rgb=mix(side_rgb,textureGrad(scan_color,c_uv,dx_c,dy_c).rgb,crown);
		arm=mix(side_arm,textureGrad(scan_arm,c_uv,dx_c,dy_c).rgb,crown);
		normal_s*=vec2(mix(-1.,1.,front),mix(1.,-1.,front));
		vec2 normal_c=textureGrad(scan_normal,c_uv,dx_c,dy_c).rg*2.-1.;
		micro_n=mix(normal_s,normal_c,crown)*source_art_profile.y;
		// Four separately attributed uncalibrated photographs contribute only small high-pass
		// monochrome rubber variation on suitable treads; never normal/AO.
		if(source_art_profile.z>=0.){
			vec2 pq=vec2(crown_p.x+float(look_index)*.173,crown_p.y+float(look_index)*.119);
			float row=mod(source_art_profile.z,2.);
			vec2 puv=vec2(fract(pq.x),(row*256.+8.+fract(pq.y)*240.)/512.);
			float captured=source_art_profile.z>=2.?texture(class_photo_residual,puv).r:texture(photo_residual,puv).r;
			photo=(captured*2.-1.)*source_art_profile.w*crown;
		}
		if(truck_sidewall_photo_enabled && crown<.98 && liner<.98){
			// Observed photographed luminance only, not inferred physical PBR.
			// Use periodic phase blends to prevent repeated scuff/mirror bands.
			vec2 pp=vec2(mix(1.-u,u,front)*6.,radial*1.6);
			vec2 base_cell=floor(pp);vec2 f=smoothstep(vec2(0.),vec2(1.),fract(pp));
			vec4 ww=vec4((1.-f.x)*(1.-f.y),f.x*(1.-f.y),(1.-f.x)*f.y,f.x*f.y);
			vec2 dx=dFdx(pp),dy=dFdy(pp);
			float observed=textureGrad(truck_sidewall_photo,pp+source_phase(base_cell,6.),dx,dy).r*ww.x;
			observed+=textureGrad(truck_sidewall_photo,pp+source_phase(base_cell+vec2(1.,0.),6.),dx,dy).r*ww.y;
			observed+=textureGrad(truck_sidewall_photo,pp+source_phase(base_cell+vec2(0.,1.),6.),dx,dy).r*ww.z;
			observed+=textureGrad(truck_sidewall_photo,pp+source_phase(base_cell+vec2(1.,1.),6.),dx,dy).r*ww.w;
			photo+=(observed*2.-1.)*.22*(1.-crown)*(1.-liner);
		}
		if(road_photo_row>=0 && crown>.02 && liner<.98){
			// These actual square source crops are not metrically calibrated.
			// Preserve their proportion at an artistic rubber-detail scale;
			// only photo luminance is supplied, never depth or normal.
			float repeats=road_photo_row==0?18.:24.;
			vec2 pp=vec2(u*repeats,v*(width*repeats/max(.001,6.2831853*radius)));
			vec2 cell=floor(pp);vec2 f=smoothstep(vec2(0.),vec2(1.),fract(pp));
			vec4 ww=vec4((1.-f.x)*(1.-f.y),f.x*(1.-f.y),(1.-f.x)*f.y,f.x*f.y);
			vec2 q0=pp+source_phase(cell,repeats),q1=pp+source_phase(cell+vec2(1.,0.),repeats);
			vec2 q2=pp+source_phase(cell+vec2(0.,1.),repeats),q3=pp+source_phase(cell+vec2(1.,1.),repeats);
			float row=float(road_photo_row)*512.+8.;
			vec2 dx=dFdx(pp)*vec2(1.,496./1024.),dy=dFdy(pp)*vec2(1.,496./1024.);
			float observed=textureGrad(road_tread_photo,vec2(fract(q0.x),(row+fract(q0.y)*496.)/1024.),dx,dy).r*ww.x;
			observed+=textureGrad(road_tread_photo,vec2(fract(q1.x),(row+fract(q1.y)*496.)/1024.),dx,dy).r*ww.y;
			observed+=textureGrad(road_tread_photo,vec2(fract(q2.x),(row+fract(q2.y)*496.)/1024.),dx,dy).r*ww.z;
			observed+=textureGrad(road_tread_photo,vec2(fract(q3.x),(row+fract(q3.y)*496.)/1024.),dx,dy).r*ww.w;
			photo+=(observed*2.-1.)*(road_photo_row==0?.18:.14)*crown*(1.-liner);
		}
		if(pair_observed_enabled && liner<.98){
			float repeats=pair_observed_settings.z;
			vec2 crown_uv=vec2(u*repeats,v*(width*repeats/max(.001,6.2831853*radius)));
			vec2 wall_uv=vec2(mix(1.-u,u,front)*repeats,radial*repeats*.30);
			vec2 pp=mix(wall_uv,crown_uv,smoothstep(.15,.80,crown));
			vec2 cell=floor(pp);vec2 f=smoothstep(vec2(0.),vec2(1.),fract(pp));
			vec4 ww=vec4((1.-f.x)*(1.-f.y),f.x*(1.-f.y),(1.-f.x)*f.y,f.x*f.y);
			vec2 dx=dFdx(pp),dy=dFdy(pp);
			vec2 observed=textureGrad(pair_observed_rubber,pp+source_phase(cell,repeats),dx,dy).rg*ww.x;
			observed+=textureGrad(pair_observed_rubber,pp+source_phase(cell+vec2(1.,0.),repeats),dx,dy).rg*ww.y;
			observed+=textureGrad(pair_observed_rubber,pp+source_phase(cell+vec2(0.,1.),repeats),dx,dy).rg*ww.z;
			observed+=textureGrad(pair_observed_rubber,pp+source_phase(cell+vec2(1.,1.),repeats),dx,dy).rg*ww.w;
			float top=(observed.r*2.-1.)*pair_observed_settings.x*crown;
			float side=(observed.g*2.-1.)*pair_observed_settings.y*(1.-crown);
			photo+=(top+side)*(1.-liner);
		}
	}

	float groove=(1.0-tread.r)*crown;
	float marked=side.r*(1.0-crown)*(1.0-liner);
	vec3 base_tint=compound_albedo;
	if(livery_neutral){
		// The source scan is warm-tinted in the previous garage. Preserve
		// luminance and relief while cancelling the baked chroma on rubber.
		float gray=dot(rgb,vec3(.2126,.7152,.0722));
		float base_gray=dot(base_tint,vec3(.2126,.7152,.0722));
		rgb=mix(rgb,vec3(gray),.88);base_tint=mix(base_tint,vec3(base_gray),.85);
	}
	vec3 rubber=base_tint*(0.66+0.74*arm.r)+rgb*0.39;
	if(source_art_v1){
		// Carbon-black rubber is nearly achromatic; color accents still
		// come only from the existing earned livery masks below.
		float gray=dot(base_tint,vec3(.2126,.7152,.0722));
		float micro_gray=dot(rgb,vec3(.2126,.7152,.0722));
		float scan_variation=clamp(log(max(.0002,micro_gray)/.00152),-1.6,1.6)*(source_art_v2?mix(.048,.10,crown):.10);
		rubber=mix(base_tint,vec3(gray),.90)*source_art_profile.x*(1.+scan_variation+photo);
	}

	float molded_gain=pair_observed_enabled?pair_mold_gains.x:(source_art_v2?.12:.10);
	ALBEDO=mix(rubber*(1.0-groove*.30)*(1.0+marked*molded_gain),vec3(.014,.0145,.015),liner);
	ROUGHNESS=mix(clamp(compound_roughness+(arm.g-.7)*.30+groove*.12-marked*(source_art_v2?.047:.035),.42,.98),.65,liner);
	// Decal uses original undeformed coordinates, so it remains aligned
	// with tire flex. Explicitly exclude tread crown, inner liner and bead
	// opening. Roughness, scan normal and wear remain those of rubber.
	if(livery_index>=0&&livery_index<30){
		float face=(1.0-smoothstep(.04,.18,crown))*(1.0-smoothstep(.02,.10,liner))*
			smoothstep(.10,.15,radial)*(1.0-smoothstep(.68,.72,radial))*
			smoothstep(.17,.24,abs(tire_pos.z)/max(width,.001));
		vec2 lu=vec2(mix(1.0-u,u,front),(float(livery_index)*64.0+3.5+clamp(radial,0.0,1.0)*57.0)/1920.0);
		vec3 masks=clamp(texture(livery_masks,lu).rgb*face,vec3(0.0),vec3(1.0));
		float texture_variation=.70+.30*arm.r;
		ALBEDO=mix(ALBEDO,livery_primary*texture_variation,masks.r*.86);
		ALBEDO=mix(ALBEDO,livery_secondary*texture_variation,masks.g*.82);
		ALBEDO=mix(ALBEDO,livery_ink*texture_variation,masks.b*.82);
		ROUGHNESS=mix(ROUGHNESS,clamp(ROUGHNESS*.91,.48,.94),max(masks.r,max(masks.g,masks.b))*.45);
	}
	vec3 ground=texture(soil_sectors,vec2(u,.5)).rgb;
	float dirt=clamp(ground.r*(crown+part.g*.30)*(1.0-liner),0.0,.92);
	vec3 soil=mix(vec3(.105,.079,.050),vec3(.045,.031,.018),clamp(ground.g,0.0,1.0));
	ALBEDO=mix(ALBEDO,soil,dirt);
	ROUGHNESS=mix(ROUGHNESS,mix(.91,.57,ground.g),dirt);
	ALBEDO=mix(ALBEDO,vec3(.72,.79,.84),clamp(ground.b*crown,0.0,.85));
	METALLIC=0.0;
	SPECULAR=0.46;
	AO=mix(0.72+arm.r*.28-groove*.16,.82,liner);
	AO_LIGHT_AFFECT=0.18;
	vec2 detail=mix((side.gb*2.0-1.0)*vec2(mix(-1.0,1.0,front),mix(1.0,-1.0,front))*(pair_observed_enabled?pair_mold_gains.y:1.0),(tread.ba*2.0-1.0)*(pair_observed_enabled?pair_mold_gains.z:.26),crown);
	detail=(detail+micro_n*(source_art_v1?(source_art_v2?mix(.62,.85,crown):.85):.26))*(1.0-liner*.8);
	vec3 base=normalize(NORMAL);
	vec3 t=normalize(azimuth_view-base*dot(azimuth_view,base));
	vec3 b=normalize(cross(base,t));
	NORMAL=normalize(base*sqrt(max(.02,1.0-dot(detail,detail)))+t*detail.x+b*detail.y);
	// Visual charring and glossy blistered/melting patches, driven solely by
	// existing hazard exposure. Never modifies the collision envelope.
	if (thermal_char>0.001) {
		float blister=0.5+0.5*sin(theta*43.0+sin(tire_pos.z/max(width,.01)*37.0)*2.0);
		float damage=smoothstep(.12,.95,thermal_char*(.70+.65*blister));
		ALBEDO=mix(ALBEDO,vec3(.008,.006,.005),damage*.92);
		ROUGHNESS=mix(ROUGHNESS,.22+.39*blister,damage);
		EMISSION+=vec3(.055,.009,.001)*thermal_heat*damage*blister;
	}
}


