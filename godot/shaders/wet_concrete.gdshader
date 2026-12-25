shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 world_pos;
float h(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);
}
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec2 p = world_pos.xz;
	float broad = noise(p*0.55);
	float grain = noise(p*42.0);
	float wet = smoothstep(0.42,0.61,noise(p*0.35)+0.17*noise(p*2.7));
	vec2 tile = abs(fract(p/4.0+0.5)-0.5);
	float seam = smoothstep(0.485,0.499,max(tile.x,tile.y));
	ALBEDO = mix(vec3(0.16,0.18,0.20),vec3(0.065,0.078,0.09),wet) * (0.78+0.25*broad+0.12*grain) * (1.0-seam*0.45);
	ROUGHNESS = mix(0.88,0.19,wet);
	METALLIC = 0.03;
}
