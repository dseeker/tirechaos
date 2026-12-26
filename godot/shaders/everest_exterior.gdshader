shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
varying vec3 world_p;
varying vec3 world_n;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec3 n=normalize(world_n);
 float slope=1.-abs(n.y),alt=world_p.y+5000.;
 // Actual DEM morphology controls fallback pigment, not source land cover.
 // No claimed satellite coverage outside the registered 7.68km playfield.
 float snowline=smoothstep(5200.,6250.,alt);
 float rock=clamp(smoothstep(.125,.52,slope)*.85+(1.-snowline)*.72,0.,1.);
 vec3 stone=mix(vec3(.135,.138,.139),vec3(.205,.198,.183),smoothstep(.2,.8,slope));
 vec3 snow=vec3(.45,.48,.51);
 ALBEDO=mix(snow,stone,rock);ROUGHNESS=.88;SPECULAR=.08;
}
