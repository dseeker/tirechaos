shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform bool ice = false;
varying vec3 world_p;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() { world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec2 p=world_p.xz;
	if (ice) {
		float clouds=noise(p*1.1)*0.55+noise(p*6.0)*0.25+noise(p*32.0)*0.20;
		float scratches=pow(abs(sin(p.y*180.0 + 1.6*noise(vec2(p.x*0.1,p.y*8.0)))),25.0);
		float blade=pow(abs(sin(p.y*25.0 + p.x*0.3)),28.0);
		ALBEDO=mix(vec3(0.13,0.28,0.37),vec3(0.58,0.76,0.82),clouds)+scratches*0.055+blade*0.025;
		ROUGHNESS=mix(0.18,0.43,clouds)+scratches*0.05;
		SPECULAR=0.56;
	} else {
		float plank=floor((p.y+0.001)/0.23);
		float end=floor((p.x+hash(vec2(plank,3.0))*2.3)/2.3);
		float edge=abs(fract(p.y/0.23)-0.5);
		float seam=smoothstep(0.482,0.50,edge);
		float grain=noise(vec2(p.x*12.0,p.y*135.0));
		float longgrain=noise(vec2(p.x*1.5,p.y*65.0));
		vec3 color=mix(vec3(0.36,0.19,0.074),vec3(0.65,0.42,0.22),hash(vec2(plank,end)));
		ALBEDO=color*(0.78+0.22*grain+0.15*longgrain)*(1.0-0.36*seam);
		ROUGHNESS=0.29+0.16*grain;
		SPECULAR=0.47;
	}
}
