shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// One shallow flowing mesh, physically carved bed. Vertex red is measured
// water-to-collision-bed separation; no geometry writes and no fake splashes.
uniform sampler2D sky_panorama : source_color, filter_linear, repeat_enable;
uniform float sky_energy=.82;
uniform vec3 sun_direction=vec3(0,1,0);
uniform float lake_clock=0.0;
uniform bool meadow_water_art=false;
uniform int impact_count=0;
uniform vec4 impacts[8];
varying vec3 wp;
varying float bed;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	bed=COLOR.r;
}
void fragment(){
	if(bed<=.005){discard;}
	vec2 p=wp.xz;
	float phase=UV.x*19.0-lake_clock*3.1;
	float wave=sin(phase+p.y*1.1)+sin(p.x*.8-p.y*1.35-lake_clock*2.7);
	vec3 n=normalize(vec3(.045*wave,1.,.026*cos(phase+p.y*.6)));
	if(meadow_water_art) n=normalize(n+vec3(.022*sin(p.x*17.1+p.y*8.6-lake_clock*4.4),0.,.019*cos(p.x*8.3-p.y*13.9+lake_clock*3.6)));
	float edge=1.-abs(UV.y*2.-1.);
	float foam=(1.-smoothstep(.02,.11,bed))*(meadow_water_art?.035:.28)*max(.15,sin(phase+p.y));
	for(int i=0;i<8;i++){
		if(i>=impact_count){break;}
		float age=lake_clock-impacts[i].z;
		float dist=length(p-impacts[i].xy);
		float ring=exp(-pow(dist-age*2.7,2.)*11.)*exp(-max(age,0.)*1.5);
		foam+=ring*(meadow_water_art?.22:.56);
		n.xz+=normalize(p-impacts[i].xy+vec2(.001))*ring*.13;
	}
	vec3 eye=normalize(CAMERA_POSITION_WORLD-wp);
	vec3 refl=reflect(-eye,normalize(n));
	vec2 uv_sky=vec2(atan(refl.x,-refl.z)/(2.*PI)+.5,acos(clamp(refl.y,-1.,1.))/PI);
	vec3 sky=texture(sky_panorama,uv_sky).rgb;
	sky=sky/(sky+vec3(1.))*1.65;
	float fresnel=.04+.96*pow(1.-max(dot(eye,n),0.),5.);
	vec3 bed_col=meadow_water_art?mix(vec3(.17,.19,.09),vec3(.035,.075,.060),1.-exp(-bed*8.)):mix(vec3(.22,.29,.15),vec3(.04,.16,.12),clamp(bed*4.,0.,1.));
	float reflectance=meadow_water_art?.02037+.97963*pow(1.-max(dot(eye,normalize(n)),0.),5.):clamp(fresnel+.13,0.,.86);
	vec3 water=mix(bed_col,sky*sky_energy,reflectance);
	water+=vec3(.65,.56,.40)*pow(max(dot(refl,normalize(sun_direction)),0.),70.)*(meadow_water_art?.12:.32);
	ALBEDO=mix(water,vec3(.68,.77,.71),clamp(foam,0.,.62));
	ALPHA=smoothstep(.005,.04,bed)*smoothstep(0.,.10,edge);
}
