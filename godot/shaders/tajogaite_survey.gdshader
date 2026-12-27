shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Actual PNOA orthophoto in the DSM coordinate reference system. The
// photographed illumination is not calibrated albedo; use its geographic
// tone/color together with existing licensed local rock scan detail.
uniform sampler2D source_ortho:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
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
	vec3 w=pow(abs(n),vec3(4.));w/=max(.001,w.x+w.y+w.z);
	vec3 detail=texture(rock_albedo,world_p.zy/2.42).rgb*w.x
	          +texture(rock_albedo,world_p.xz/2.42).rgb*w.y
	          +texture(rock_albedo,world_p.xy/2.42).rgb*w.z;
	float luma=dot(detail,vec3(.2126,.7152,.0722));
	float near_weight=(1.-smoothstep(8.,95.,length(VERTEX)))*(distant_backdrop?.12:1.);
	// Keep unique source macro color and morphology; a bounded small-scale
	// modulator adds real close-up rock texture without a new repeating
	// kilometer pattern. Not a claim of measured surface reflectance.
	vec3 col=clamp(photo*1.58+vec3(.012),0.,.75)*mix(1.,clamp(.65+luma*4.,.70,1.35),near_weight);
	vec3 nm=texture(rock_normal,world_p.xz/2.42).xyz*2.-1.;
	NORMAL_MAP=normalize(vec3(nm.xy*.60,nm.z))*.5+.5;
	NORMAL_MAP_DEPTH=near_weight*smoothstep(.35,.8,abs(n.y))*.96;
	ROUGHNESS=mix(.92,clamp(texture(rock_roughness,world_p.xz/2.42).r,.65,.98),near_weight);
	SPECULAR=.21;
	AO=1.;
	// Fictional heat is a separate, clearly authored game layer, not a
	// recorded eruption. Match the CPU's six signed-distance ellipses.
	float sd=heat_distance(world_p.xz);
	float heat=distant_backdrop?0.:(1.-smoothstep(-.4,.4,sd));
	if(heat>.001){
		vec2 p=world_p.xz/1.26+vec2(wind_clock*.07,-wind_clock*.03);
		float hot=veins(p);
		col=mix(col,vec3(.065,.025,.018),heat);
		col=mix(col,vec3(.34,.055,.006),heat*hot);
		EMISSION=vec3(2200.,250.,15.)*heat*hot+vec3(30.,4.,.3)*heat;
		ROUGHNESS=mix(ROUGHNESS,.55,heat);
		NORMAL_MAP_DEPTH*=1.-heat*.55;
	}
	ALBEDO=col;
}
