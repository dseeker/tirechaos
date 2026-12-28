shader_type canvas_item;
render_mode unshaded;
// Authored optical approximation after 3D tonemapping and before the HUD.
// Single back-buffer pass; no compositor compute stage or native extension.
uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength : hint_range(0.0,0.004)=0.0;
uniform float distortion : hint_range(-0.02,0.025)=0.0;
uniform vec2 sun_uv=vec2(-2.0);
uniform float sun_strength : hint_range(0.0,1.0)=0.0;
uniform vec4 sun_tint : source_color=vec4(1.0,.90,.76,1.0);
uniform float dirt_strength : hint_range(0.0,0.08)=0.0;
// Sensor-plane dust derived from a real, public-domain optical reference.
// This is linear mask data, not a display-sRGB color texture.
uniform sampler2D photographic_dust_mask : filter_linear, repeat_disable;
uniform bool photographic_dust_active=false;
uniform float photographic_dust_strength : hint_range(0.0,0.034)=0.0;
uniform bool reduced_backend=false;
uniform float film_grade_strength : hint_range(0.0,1.0)=0.0;

float luma(vec3 c) { return dot(c,vec3(.2126,.7152,.0722)); }
float norm_radius2(vec2 uv,float aspect) {
	vec2 p=(uv-.5)*2.0*vec2(aspect,1.0);
	return dot(p,p)/(aspect*aspect+1.0);
}
vec2 optics_uv(vec2 uv,float aspect) {
	vec2 p=uv-.5;
	float r2=norm_radius2(uv,aspect);
	// Inverse radial distortion with enough overscan for positive k and
	// dispersion. No black corners or edge clamp smearing in the frame.
	float crop=1.0/(1.0+max(distortion,0.0)+strength);
	return vec2(.5)+p*(1.0+distortion*r2)*crop;
}
float hex_distance(vec2 p) {
	p=abs(p);
	return max(p.y,dot(p,vec2(.8660254,.5)));
}
float soft_ghost(vec2 p,float size) {
	float h=hex_distance(p)/max(size,.0001);
	float ring=(h-.92)*5.0;
	return (1.0-smoothstep(.86,1.0,h))*.25+exp(-ring*ring)*.35;
}
float hash21(vec2 a) { return fract(sin(dot(a,vec2(123.4,247.1)))*43758.5453); }
float stable_dust(vec2 p,float density,float width) {
	vec2 cell=floor(p*density);
	vec2 local=fract(p*density)-.5;
	vec2 offset=(vec2(hash21(cell),hash21(cell+17.0))-.5)*.62;
	float distance_to_spot=length(local-offset);
	float presence=step(.73,hash21(cell+43.1));
	return (1.0-smoothstep(width*.18,width,distance_to_spot))*presence;
}
// Display-referred, bounded original film response; not a measured stock LUT.
// Contrast pivots in midtones; the toe and shoulder preserve endpoints.
vec3 film_grade(vec3 c,vec2 uv,float radius2,float amount,vec2 pixel_size) {
	float y=clamp(luma(c),0.0,1.0);
	float low=exp(-pow((y-.22)/.24,2.0));
	float mid=exp(-pow((y-.65)/.30,2.0));
	float roll=smoothstep(.73,1.0,y);
	float dy=y*(1.0-y)*(-.16*low+.13*mid)-.08*roll*(1.0-y);
	vec3 rgb=c+vec3(dy*amount);
	float chroma=1.0-amount*(.025+.055*roll);
	rgb=mix(vec3(luma(rgb)),rgb,chroma);
	// Subtle warm/cool split only in existing colored pixels, not white snow.
	float saturation=max(max(c.r,c.g),c.b)-min(min(c.r,c.g),c.b);
	vec3 tint=mix(vec3(-.006,0.0,.008),vec3(.007,.001,-.005),smoothstep(.2,.8,y));
	rgb+=tint*saturation*amount;
	float edge=smoothstep(.28,1.0,radius2);
	rgb*=1.0-edge*amount*(reduced_backend?.023:.045);
	// Tiny, non-temporal display-sensor grain. No grain on reduced Web tier.
	if(!reduced_backend) {
		float grain=hash21(floor(uv/pixel_size*.72))-.5;
		rgb+=vec3(grain*.007*amount*smoothstep(.03,.25,y)*(1.0-smoothstep(.70,1.0,y)));
	}
	return rgb;
}
void fragment() {
	vec2 uv=SCREEN_UV;
	float aspect=SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x;
	vec2 center_uv=optics_uv(uv,aspect);
	vec2 radial=center_uv-vec2(.5);
	float rr=norm_radius2(uv,aspect);
	// Lateral chromatic aberration rises toward frame edges, center sharp.
	vec2 offset=radial*rr*strength;
	vec2 lo=SCREEN_PIXEL_SIZE*.5;
	vec2 hi=vec2(1.0)-lo;
	vec3 mid=textureLod(scene_color,clamp(center_uv,lo,hi),0.0).rgb;
	float red=textureLod(scene_color,clamp(center_uv+offset,lo,hi),0.0).r;
	float blue=textureLod(scene_color,clamp(center_uv-offset,lo,hi),0.0).b;
	vec3 result=vec3(red,mid.g,blue);

	// Lens ghosts are centered along the optical axis opposite the actual
	// visible projected solar source. CPU geometry occlusion plus source
	// image luminance suppresses glows from behind mountains/cloud cover.
	if(sun_strength>.0002 && sun_uv.x>=0.0 && sun_uv.x<=1.0 && sun_uv.y>=0.0 && sun_uv.y<=1.0) {
		float source_luma=luma(textureLod(scene_color,clamp(sun_uv,lo,hi),0.0).rgb);
		float energy=sun_strength*smoothstep(.58,.93,source_luma);
		vec2 sun_display=sun_uv;
		sun_display+=sun_uv-optics_uv(sun_display,aspect);
		sun_display+=sun_uv-optics_uv(sun_display,aspect);
		vec2 aspect_vec=vec2(aspect,1.0);
		vec2 d=(uv-sun_display)*aspect_vec;
		float dist=length(d);
		float core=exp(-dist*dist/.00055)*.17;
		float halo=exp(-dist*dist/.013)*.035;
		vec2 axis=sun_display-vec2(.5);
		vec2 ghost1=(uv-(vec2(.5)-axis*.43))*aspect_vec;
		float ghosts=soft_ghost(ghost1,.065)*.067;
		vec3 ghost_color=vec3(.66,.83,.67)*ghosts;
		if(!reduced_backend) {
			vec2 ghost2=(uv-(vec2(.5)-axis*.81))*aspect_vec;
			vec2 ghost3=(uv-(vec2(.5)+axis*.21))*aspect_vec;
			ghost_color+=vec3(.86,.64,.47)*soft_ghost(ghost2,.035)*.065;
			ghost_color+=vec3(.62,.67,.91)*soft_ghost(ghost3,.083)*.028;
			// Very faint diffraction spikes, not a screen-filling star.
			float spikes=exp(-abs(d.y)*260.0-abs(d.x)*25.0)
				+exp(-abs(d.x)*240.0-abs(d.y)*29.0);
			core+=spikes*.012;
			// Stable authored lens-plane contamination, visible only under
			// strong incident light and local bright/veiling highlights.
			vec2 lens_plane=(uv-.5)*aspect_vec;
			float highlight=smoothstep(.47,.96,luma(mid)+halo*3.0);
			float edge=smoothstep(.08,.60,rr);
			if(photographic_dust_active) {
				// Crop, rather than stretch, the real 3:2 sensor map. Dirt
				// stays fixed to the optical plane and only scatters bright light.
				vec2 span=vec2(min(1.0,aspect/1.5),min(1.0,1.5/aspect));
				vec2 dust_uv=(uv-.5)*span+.5;
				float dust=texture(photographic_dust_mask,dust_uv).r;
				result+=sun_tint.rgb*photographic_dust_strength*energy*dust*highlight*edge;
			} else {
				float dust=stable_dust(lens_plane,20.0,.19)*.55
					+stable_dust(lens_plane,9.0,.24)*.45;
				result+=sun_tint.rgb*dirt_strength*energy*dust*highlight*edge;
			}
		}
		result+=energy*(sun_tint.rgb*(core+halo)+ghost_color);
	}
	if(film_grade_strength>.0001) result=film_grade(result,uv,rr,film_grade_strength,SCREEN_PIXEL_SIZE);
	COLOR=vec4(result,1.0);
}
