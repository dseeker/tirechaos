shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Actual PNOA orthophoto in the DSM coordinate reference system. The
// photographed illumination is not calibrated albedo; use its geographic
// tone/color together with existing licensed local rock scan detail.
uniform sampler2D source_ortho:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D measured_normal:filter_linear_mipmap_anisotropic,repeat_disable;
uniform bool use_measured_normal=false;
uniform sampler2D rock_albedo:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_roughness:filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 authored_heat_sites[6];
uniform float wind_clock=0.0;
uniform bool distant_backdrop=false;
varying vec3 world_p;
varying vec3 world_n;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float veins(vec2 p) {
	vec2 cell=floor(p),f=fract(p); float a=100.,b=100.;
	for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
		vec2 o=vec2(float(i),float(j));vec2 q=o+vec2(hash(cell+o),hash(cell+o+vec2(24.1,7.9)))-f;
		float d=dot(q,q);if(d<a){b=a;a=d;}else if(d<b){b=d;}
	}
	return 1.-smoothstep(.012,.10,sqrt(b)-sqrt(a));
}
float heat_distance(vec2 p){
	float d=1000000.;
	for(int i=0;i<6;i++){
		vec4 s=authored_heat_sites[i];
		d=min(d,(length((p-s.xy)/s.zw)-1.)*min(s.z,s.w));
	}
	return d;
}
void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	// WMS bounding box 218900.634 / 3168160.28 to 220077.704 /
	// 3169091.611. World axes +x west, +z north, both in metres.
	vec2 uv=(vec2(847.866,470.111)-world_p.xz)/vec2(1177.070,931.331);
	vec3 photo=texture(source_ortho,uv).rgb;
	vec3 n=normalize(world_n);
	// Genuine georeferenced slope normal, decoded from the upward
	// octahedral hemisphere. No gain, displacement or inferred lithology.
	// Keep the full masked stencil: filtered samples touching voids fall
	// back to the existing measured mesh, never extrapolate a normal.
	if(use_measured_normal){
		vec3 sample_normal=texture(measured_normal,uv).rgb;
		vec2 oct=sample_normal.rg*2.-1.;
		vec3 survey_n=normalize(vec3(oct.x,max(0.,1.-abs(oct.x)-abs(oct.y)),oct.y));
		float valid=smoothstep(.995,1.,sample_normal.b);
		float compatible=smoothstep(.05,.4,dot(n,survey_n));
		n=normalize(mix(n,survey_n,valid*compatible));
	}
	vec3 w=pow(abs(n),vec3(4.));w/=max(.001,w.x+w.y+w.z);
	float near_weight=(1.-smoothstep(8.,95.,length(VERTEX)))*(distant_backdrop?0.:1.);
	float fine_weight=(1.-smoothstep(5.,40.,length(VERTEX)))*near_weight;
	vec3 col=clamp(photo*1.24+vec3(.009),0.,.70);
	vec3 bump=vec3(0.);
	ROUGHNESS=.96;
	SPECULAR=.12;
	AO=1.;
	if(near_weight>.001){
		// Genuine scanned rock in world metres, two scales. Preserve the unique
		// same-year PNOA macro color; neither blend changes source elevations.
		vec3 tex_x=texture(rock_albedo,world_p.zy/2.42).rgb;
		vec3 tex_y=texture(rock_albedo,world_p.xz/2.42).rgb;
		vec3 tex_z=texture(rock_albedo,world_p.xy/2.42).rgb;
		vec3 detail=tex_x*w.x+tex_y*w.y+tex_z*w.z;
		float luma=dot(detail,vec3(.2126,.7152,.0722));
		vec3 grain=texture(rock_albedo,world_p.zy/.72).rgb*w.x
		          +texture(rock_albedo,world_p.xz/.72).rgb*w.y
		          +texture(rock_albedo,world_p.xy/.72).rgb*w.z;
		float fine_luma=dot(grain,vec3(.2126,.7152,.0722));
		// Orthophoto contains baked illumination. The local scan supplies
		// small-scale contrast, not a fictional new lithology or displacement.
		col*=mix(1.,clamp(.65+luma*5.0,.62,1.52),near_weight)
		         *mix(1.,clamp(.75+fine_luma*3.4,.74,1.28),fine_weight);
		// Triplanar tangent gradients projected into world space, then onto the
		// source normal's actual tangent plane: steep walls receive the same
		// real micro-normal texture, without the prior horizontal-only smear.
		vec3 nx=texture(rock_normal,world_p.zy/2.42).xyz*2.-1.;
		vec3 ny=texture(rock_normal,world_p.xz/2.42).xyz*2.-1.;
		vec3 nz=texture(rock_normal,world_p.xy/2.42).xyz*2.-1.;
		vec3 nx2=texture(rock_normal,world_p.zy/.72).xyz*2.-1.;
		vec3 ny2=texture(rock_normal,world_p.xz/.72).xyz*2.-1.;
		vec3 nz2=texture(rock_normal,world_p.xy/.72).xyz*2.-1.;
		vec3 p1=vec3(0.,nx.y,nx.x)*w.x+vec3(ny.x,0.,ny.y)*w.y+vec3(nz.x,nz.y,0.)*w.z;
		vec3 p2=vec3(0.,nx2.y,nx2.x)*w.x+vec3(ny2.x,0.,ny2.y)*w.y+vec3(nz2.x,nz2.y,0.)*w.z;
		bump=(p1-n*dot(p1,n))*near_weight*1.55+(p2-n*dot(p2,n))*fine_weight*.62;
		float r=texture(rock_roughness,world_p.zy/2.42).r*w.x
		       +texture(rock_roughness,world_p.xz/2.42).r*w.y
		       +texture(rock_roughness,world_p.xy/2.42).r*w.z;
		ROUGHNESS=mix(.96,clamp(.73+r*.24,.80,.98),near_weight);
	}
	// Fictional heat is a separate, clearly authored game layer, not a
	// recorded eruption. Match the CPU's six signed-distance ellipses.
	float sd=heat_distance(world_p.xz);
	float heat=distant_backdrop?0.:(1.-smoothstep(-.4,.4,sd));
	float foot=max(length(dFdx(world_p.xz)),length(dFdy(world_p.xz)));
	if(heat>.001){
		vec2 p=world_p.xz/1.26+vec2(wind_clock*.07,-wind_clock*.03);
		float hot=veins(p);
		// Retain warm visible liquid/crust; prevent a huge white HDR blob.
		// On thin subpixel channels converge to a stable bounded mean.
		hot=mix(hot,.20,smoothstep(.15,.80,foot));
		col=mix(col,vec3(.065,.025,.018),heat);
		col=mix(col,vec3(.34,.055,.006),heat*hot);
		EMISSION=(vec3(200.,25.,1.5)*hot+vec3(6.,.65,.045))*heat;
		ROUGHNESS=mix(ROUGHNESS,.70,heat);
		bump*=1.-heat*.55;
	}
	NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(n+bump));
	ALBEDO=col;
}
