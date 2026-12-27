shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Actual PNOA orthophoto in the DSM coordinate reference system. The
// photographed illumination is not calibrated albedo; use its geographic
// tone/color together with existing licensed local rock scan detail.
uniform sampler2D source_ortho:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D measured_normal:filter_linear_mipmap_anisotropic,repeat_disable;
uniform bool use_measured_normal=false;
uniform bool irregular_heat_art=false;
uniform bool thermal_skin_art=false;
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
// Fictional flowing lava only; site centres and mask remain original.
// Stable local direction = downhill least-squares fit to the actual 1m
// survey posts within 75% of each authored ellipse. No invented elevation.
const vec2 HEAT_FLOW[6]=vec2[6](vec2(.790484,-.612483),vec2(.658721,-.752387),
    vec2(.356839,-.934166),vec2(.856228,-.516598),vec2(.894351,-.447365),vec2(.948350,-.317226));
float heat_noise(vec2 p){
	vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);
}
int heat_chart_site(vec2 p){
	float d=1000000.;int selected=0;
	for(int i=0;i<6;i++){
		vec4 s=authored_heat_sites[i];
		float q=(length((p-s.xy)/s.zw)-1.)*min(s.z,s.w);
		if(q<d){d=q;selected=i;}
	}
	return selected;
}
// Melt coverage, crust folds, relative heat and rare tiny bubble pulse.
vec4 irregular_surface(vec2 uv,float sd,float foot,float clock){
	// Local source-slope flow chart. Uneven continuous warp, not a grid.
	vec2 flow=uv-vec2(clock*.29,0.);
	vec2 warp=flow+(vec2(heat_noise(flow/vec2(6.7,3.8)+vec2(19.,7.)),
	                         heat_noise(flow/vec2(7.9,2.7)+vec2(51.,29.)))-.5)*2.1;
	float broad=heat_noise(warp/vec2(6.4,3.2)+vec2(17.,34.));
	float ribbon=heat_noise(warp/vec2(4.5,.92)+vec2(27.,9.));
	float tongue=.53*broad+.47*ribbon;
	float core=smoothstep(.04,1.20,-sd);
	// A visibly warm but irregular inner margin. Never extends past sd=0.
	float inner=(1.-smoothstep(.10,.85,-sd))*.20*mix(.55,1.,broad);
	float coverage=smoothstep(.43,.64,tongue)*core;
	float shoulder=smoothstep(.39,.48,tongue)*(1.-smoothstep(.48,.60,tongue))*core;
	float phase=warp.x*4.8+heat_noise(warp/vec2(2.4,.74)+vec2(13.,61.))*7.2
	           +sin(warp.y*1.35+heat_noise(warp/2.1)*4.0)*2.6;
	float fold=pow(.5+.5*cos(phase),2.3);
	float grain=heat_noise(warp/vec2(.64,.22)+vec2(41.,28.));
	float fine_fade=1.-smoothstep(.09,.55,foot);
	fold=mix(.43,fold,fine_fade);
	grain=mix(.50,grain,fine_fade);
	float hot=clamp(coverage*.92+shoulder*.16+inner,0.,1.);
	// Sparse centimetre-scale blisters in the molten tongues only.
	vec2 cell=floor(flow/.76);vec2 local=fract(flow/.76)-vec2(.5);
	float age=fract(clock*.36+hash(cell+vec2(7.,81.)));
	float bubble=sin(age*3.14159265)*(1.-smoothstep(.019,.065,abs(length(local)-mix(.045,.15,age))))
	             *smoothstep(.88,.995,hash(cell+vec2(26.,79.)))*coverage*fine_fade;
	float thermal=clamp(.24+.54*tongue+.19*coverage+.07*(grain-.5),0.,1.);
	return vec4(clamp(hot+bubble*.14,0.,1.),mix(fold,.45+.15*grain,coverage),thermal,bubble);
}
// A second source-scope fictional liquid-skin look. Existing broad
// continuous ribbons keep their coverage and physical hazard; finer
// advected radiance/streaks distinguish incandescent liquid from dark crust.
vec3 thermal_skin(vec2 chart,float foot,float clock){
	vec2 q=chart-vec2(clock*.36,0.);
	float bend=(heat_noise(q/vec2(2.5,.79)+vec2(39.,8.))-.5)*.51;
	float coarse=heat_noise(q/vec2(1.65,.43)+vec2(12.,69.));
	float fine=heat_noise(vec2(q.x/.64,(q.y+bend)/.18)+vec2(72.,21.));
	float fine_fade=1.-smoothstep(.075,.46,foot);
	fine=mix(.50,fine,fine_fade);
	// Long liquid lamellae and narrow hotter torn crust edges, never
	// tessellated polygons. Subpixel detail fades to a stable mean.
	float streak=smoothstep(.26,.73,.53*coarse+.47*fine);
	float ripple=(.5+.5*cos(q.x*13.0+coarse*7.7+bend*14.0))*fine_fade+.5*(1.-fine_fade);
	return vec3(streak,clamp(.65*coarse+.35*fine,0.,1.),ripple);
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
	if(irregular_heat_art && !distant_backdrop){
		if(sd<2.0){
		int site=heat_chart_site(world_p.xz);
		vec2 axis=HEAT_FLOW[site],side=vec2(-axis.y,axis.x);
		vec2 relative=world_p.xz-authored_heat_sites[site].xy;
		vec2 chart=vec2(dot(relative,axis),dot(relative,side))+vec2(float(site)*31.7,float(site)*19.3);
		// Dry cold bank is a surface-color transition only, not a hot
		// collider. Underlying actual geographic color and scan remain.
		float extent=.65+1.05*heat_noise(chart/2.3+vec2(18.,52.));
		float bank=sd>=0.?(1.-smoothstep(.025,extent,sd)):0.;
		col=mix(col,col*vec3(.62,.54,.49),bank*.57);
		ROUGHNESS=mix(ROUGHNESS,.97,bank*.52);
		if(sd<0.){
			// The physical hazard's exact signed-distance test is the
			// authoritative boundary. No beyond-bank fictional emission.
			vec4 field=irregular_surface(chart,sd,foot,wind_clock);
			float edge_in=smoothstep(0.,.20,-sd);
			float melt=field.x*edge_in;
			vec3 crust=mix(col*vec3(.47,.42,.38),vec3(.055,.041,.032),.54)
			           *mix(.65,1.28,field.y);
			vec3 liquid=mix(vec3(.18,.033,.005),vec3(.34,.075,.014),field.z);
			col=mix(col,mix(crust,liquid,melt),mix(.74,.97,edge_in));
			// Bounded warm red-orange radiance, no white HDR clipping.
			vec3 radiance=mix(vec3(1.,.075,.006),vec3(1.,.27,.018),field.z);
			float liquid_intensity=mix(160.,440.,field.z)*melt;
			EMISSION=(radiance*liquid_intensity+vec3(5.,.65,.045)*edge_in);
			ROUGHNESS=mix(.90,.45,melt);
			SPECULAR=mix(.12,.22,melt);
			// Fine rippled crust is only shading, no physical displacement.
			vec3 folded=vec3(axis.x,0.,axis.y)*(field.y-.5)*.24*near_weight*(1.-melt);
			bump=bump*(1.-melt*.80)+(folded-n*dot(n,folded));
			if(thermal_skin_art){
				vec3 skin=thermal_skin(chart,foot,wind_clock);
				float exposed=smoothstep(.14,.66,melt);
				float temp=clamp(field.z*.68+skin.y*.32,0.,1.);
				float tear=smoothstep(.30,.73,skin.x)*mix(.72,1.08,skin.z);
				float hot_core=clamp((.36+.64*tear)*melt,0.,1.);
				vec3 stone=crust*mix(.52,1.20,field.y);
				vec3 vivid=mix(vec3(.20,.037,.006),vec3(.48,.12,.014),temp)
				          *mix(.73,1.15,skin.x);
				col=mix(col,mix(stone,vivid,exposed),mix(.52,.90,edge_in));
				// Bounded incandescent hue, no white emissive plume. Existing
				// glow/lighting and the exact sd<0 hazard are untouched.
				vec3 thermal_hue=mix(vec3(1.,.075,.006),vec3(1.,.34,.026),temp);
				float intensity=mix(380.,1180.,temp)*hot_core;
				EMISSION=(thermal_hue*intensity+vec3(7.,.72,.05)*edge_in)*edge_in;
				ROUGHNESS=mix(.92,.29,exposed);
				SPECULAR=mix(.10,.29,exposed);
				bump*=1.-exposed*.86;
			}
		}
		}
	}else if(heat>.001){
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
