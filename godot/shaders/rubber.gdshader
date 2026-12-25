shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float radius = 0.4;
uniform float width = 0.25;
uniform float tread = 1.0;
uniform float compression : hint_range(0.0, 0.25) = 0.0;
uniform vec3 contact_normal = vec3(0.0,1.0,0.0);
uniform bool hybrid = true;
uniform bool carcass = false;
uniform bool contact_deformation=false;
// Object-space outward contact-plane normal and signed strain. Patch points
// are measured solver manifold positions converted into tire-local space.
uniform vec4 contact_patch_a=vec4(0.0,-1.0,0.0,0.0);
uniform vec4 contact_patch_b=vec4(0.0,-1.0,0.0,0.0);
uniform vec3 contact_point_a=vec3(0.0,-0.4,0.0);
uniform vec3 contact_point_b=vec3(0.0,-0.4,0.0);
uniform vec3 contact_registration=vec3(0.0);
// 0 original rubber, 1 ice, 2 flaming, 3 sticky, 4 spring, 5 rocket.
uniform int tire_style=0;
uniform vec4 style_color : source_color=vec4(0.3,0.4,0.4,1);
varying vec3 tire_pos;
varying vec3 profile_part;
varying vec3 azimuth_view;
uniform bool tire_scan_enabled=false;
uniform sampler2D tire_scan_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D tire_scan_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D tire_scan_arm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D soil_sectors:filter_linear,repeat_enable;

// Each of four scan atlas tiles has 12 texels of padded edges. The fourth
// is a seamless patch of real smooth rubber microdetail for slick/lugs/liner.
vec2 scan_uv(float u,float v,float tile) {
	return vec2(fract(u),(tile*512.0+12.0+clamp(v,0.0,1.0)*488.0)/2048.0);
}
vec2 scan_normal_xy(vec2 uv) { return texture(tire_scan_normal,uv).rg*2.0-1.0; }
float hash_grain(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise_grain(vec2 p) {
	vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash_grain(i),hash_grain(i+vec2(1,0)),f.x),mix(hash_grain(i+vec2(0,1)),hash_grain(i+vec2(1,1)),f.x),f.y);
}

// Read-only visual morph: flatten against each contact plane while bulging
// the two shoulders asymmetrically. Both surfaces of the hollow carcass use
// the same displacement field, and bead lips are shielded from distortion.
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
	float bead=smoothstep(radius*0.60,radius*0.84,radial);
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

uniform float thermal_char=0.0;
uniform float thermal_heat=0.0;
void vertex() {
	tire_pos = VERTEX;
	profile_part = COLOR.rgb;
	azimuth_view=normalize((MODELVIEW_MATRIX*vec4(-VERTEX.y,VERTEX.x,0.0,0.0)).xyz);
	if (hybrid && contact_deformation && (abs(contact_patch_a.w)+abs(contact_patch_b.w)>0.00001)) {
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
	} else if (hybrid && !contact_deformation && compression > 0.0) {
		// Compress and broaden only the contact-facing portion; collision stays rigid.
		vec3 n = normalize(transpose(mat3(MODEL_MATRIX)) * contact_normal);
		float depth = max(0.0, -dot(VERTEX, n) / radius);
		float influence = smoothstep(0.60, 1.0, depth);
		VERTEX += n * compression * radius * influence;
		VERTEX.z *= 1.0 + compression * 0.9 * influence;
	}
	// Small read-only gravity sag and hot blisters; not physical melting.
	if (thermal_char>.62) {
		vec3 gravity_local=normalize(transpose(mat3(MODEL_MATRIX))*vec3(0.0,-1.0,0.0));
		float sag=smoothstep(.62,1.0,thermal_char)*smoothstep(.0,.85,dot(normalize(VERTEX),gravity_local));
		VERTEX+=gravity_local*radius*sag*.075;
	}
}

void fragment() {
	float theta = atan(tire_pos.y, tire_pos.x);
	float across = tire_pos.z / width;
	float radial = length(tire_pos.xy);
	float face = smoothstep(radius * 0.76, radius * 0.95, radial);
	if (carcass) { face = profile_part.r; }
	float blocks = abs(sin(theta * 26.0 + abs(across) * 12.0));
	float channels = smoothstep(0.70, 0.93, blocks) * face * clamp(tread, 0.0, 1.0);
	float rib = smoothstep(0.92, 0.98, abs(sin(across * 38.0))) * face * clamp(tread, 0.0, 1.0);
	float grooves = max(channels, rib);
	float micro = sin(theta * 311.0) * sin(across * 198.0);
	ALBEDO = vec3(0.038,0.043,0.048) * (1.0 - 0.56 * grooves + micro * 0.07);
	ROUGHNESS = clamp(0.81 + grooves * 0.14 - micro * 0.025, 0.0, 1.0);
	if (carcass) {
		float sidewall = profile_part.g;
		float liner = profile_part.b;
		float molded = smoothstep(0.89,0.99,abs(sin(radial / radius * 71.0)));
		float bead = 1.0 - smoothstep(0.59,0.64,radial / radius);
		ALBEDO *= 1.0 + sidewall*(molded*0.15 + bead*0.26);
		ALBEDO = mix(ALBEDO,vec3(0.021,0.022,0.023)*(1.0+0.07*micro),liner);
		ROUGHNESS = mix(ROUGHNESS,0.64,liner);
	}
	METALLIC = 0.0;
	if (carcass && tire_scan_enabled) {
		float u=fract(theta/6.28318530718);
		float v=clamp(across+0.5,0.0,1.0);
		float radial_v=clamp((radial/radius-0.51)/0.49,0.0,1.0);
		float liner=profile_part.b;
		float crown_weight=clamp(profile_part.r*1.22,0.0,1.0)*(1.0-liner);
		vec2 shoulder=scan_uv(u,radial_v,across>=0.0?1.0:2.0);
		vec2 crown_uv=scan_uv(u,v,0.0);
		vec2 micro_uv=scan_uv(fract(u*4.0),fract(v*1.5+radial_v*0.6),3.0);
		float passenger=step(0.05,tread)*(1.0-step(1.351,tread));
		vec3 sc=texture(tire_scan_color,shoulder).rgb;
		vec3 tc=mix(texture(tire_scan_color,micro_uv).rgb,texture(tire_scan_color,crown_uv).rgb,passenger);
		vec3 sa=texture(tire_scan_arm,shoulder).rgb;
		vec3 ta=mix(texture(tire_scan_arm,micro_uv).rgb,texture(tire_scan_arm,crown_uv).rgb,passenger);
		vec3 col=mix(sc,tc,crown_weight);
		vec3 arm=mix(sa,ta,crown_weight);
		// Scanner's old rubber is genuinely dark; gently lift its low end
		// without painting solid grey or baking direct light.
		col=col*1.16+vec3(0.0105,0.0103,0.010);
		ALBEDO=mix(col,vec3(0.014,0.015,0.016)*(0.82+0.35*texture(tire_scan_color,micro_uv).r),liner);
		ROUGHNESS=mix(clamp(arm.g,0.49,0.97),0.66,liner);
		AO=mix(0.56+0.44*arm.r,0.82,liner);
		AO_LIGHT_AFFECT=0.20;
		SPECULAR=0.47;
		vec2 side_n=scan_normal_xy(shoulder);
		vec2 crown_n=mix(scan_normal_xy(micro_uv),scan_normal_xy(crown_uv),passenger);
		// Real tread grooves already exist in geometry; use only the residual
		// scan normal detail on crown, fuller relief on embossed sidewalls.
		vec2 detail=mix(side_n*0.82,crown_n*mix(0.50,0.38,passenger),crown_weight);
		detail=mix(detail,scan_normal_xy(micro_uv)*0.20,liner);
		vec3 base=normalize(NORMAL);
		vec3 tangent=normalize(azimuth_view-base*dot(azimuth_view,base));
		vec3 bitangent=normalize(cross(base,tangent));
		float nz=sqrt(max(0.03,1.0-dot(detail,detail)));
		NORMAL=normalize(base*nz+tangent*detail.x+bitangent*detail.y);
		// Angle-indexed soil travels with the actual rubber. Terrain contact
		// populates the 1D buffer; finer spatial irregularity comes from
		// multi-scale material grain and scanned groove ambient occlusion.
		vec3 ground=texture(soil_sectors,vec2(u,0.5)).rgb;
		float fleck=noise_grain(vec2(u*88.0,v*18.0))*0.66+noise_grain(vec2(u*360.0,v*92.0))*0.34;
		float band=(1.0-liner)*(0.18+0.82*crown_weight);
		float clumps=smoothstep(0.22,0.72,fleck+(1.0-arm.r)*0.42);
		float dirt=clamp(ground.r*band*(0.42+0.66*clumps),0.0,0.92);
		float damp=clamp(ground.g/max(ground.r,0.001),0.0,1.0);
		vec3 soil=mix(vec3(0.105,0.079,0.050),vec3(0.045,0.031,0.018),damp);
		ALBEDO=mix(ALBEDO,soil*(0.82+0.38*fleck),dirt);
		ROUGHNESS=mix(ROUGHNESS,mix(0.91,0.57,damp),dirt);
		float powder=clamp(ground.b*band*(0.5+0.5*clumps),0.0,0.85);
		ALBEDO=mix(ALBEDO,vec3(0.63,0.70,0.77),powder);
		ROUGHNESS=mix(ROUGHNESS,0.92,powder);
		if (tread>1.35) {
			// Distinct monster / tractor lugs retain their geometric pattern.
			ALBEDO*=1.0-0.28*grooves*crown_weight;
		}
	}
	if (tire_style>0) {
		float exterior=1.0-profile_part.b;
		float side_band=smoothstep(0.64,0.68,radial/radius)*(1.0-smoothstep(0.76,0.80,radial/radius))*profile_part.g;
		float stripe=side_band*(0.6+0.4*step(0.0,sin(theta*6.0)));
		ALBEDO=mix(ALBEDO,style_color.rgb*0.48,stripe*exterior);
		if (tire_style==1) {
			float stud=smoothstep(0.86,0.98,cos(theta*43.0))*smoothstep(0.83,0.99,cos(across*37.0))*face;
			ALBEDO=mix(ALBEDO,vec3(0.48,0.58,0.63),stud);
			METALLIC=stud*0.9;
			ROUGHNESS=mix(ROUGHNESS,0.24,stud);
		} else if (tire_style==2) {
			EMISSION=vec3(1.3,0.19,0.02)*(stripe*0.9+grooves*face*0.3)*exterior;
		} else if (tire_style==3) {
			ROUGHNESS=mix(ROUGHNESS,0.38,face);
			ALBEDO=mix(ALBEDO,style_color.rgb*0.12,face*0.55);
		} else if (tire_style==4) {
			EMISSION=style_color.rgb*stripe*0.22;
		} else if (tire_style==5) {
			EMISSION=style_color.rgb*stripe*0.5;
		}
	}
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
