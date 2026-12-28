// Native authored-Caldera material-only optional physical radiance.
// Derived Planck / official CIE photopic V(lambda) integration, graybody
// emissivity .85 assumption. No measured current eruption or heat physics.
uniform bool caldera_lava_photometry=false;
const vec3 THERMAL_LUMA=vec3(.2126,.7152,.0722);
const float LAVA_NITS[6]=float[6](372.836157318,761.236287066,1478.521379729,2745.687987127,4896.751154592,8419.213706723);
float lava_photometric_luminance(float temp_c){
 float u=clamp((temp_c-1000.)/50.,0.,5.);
 int i=min(int(floor(u)),4);
 return exp(mix(log(LAVA_NITS[i]),log(LAVA_NITS[i+1]),u-float(i)));
}
vec3 lava_photometric_emission(vec2 p,float sdf,float clock,float footprint,vec4 field){
 if(sdf>=0.||field.x<=0.)return vec3(0.);
 // Same world directional advection, local heat and hue as existing skin.
 // No new coverage, crust, normals, texture, displacement or bank changes.
 vec2 q=lava_advected(p,clock*1.65);
 vec2 uv=lava_flow_chart(p,q);
 float coarse=lava_noise(uv/vec2(1.7,.58)+vec2(16.1,72.4));
 float warp=(lava_noise(uv/vec2(2.8,.93)+vec2(41.8,13.3))-.5)*.49;
 float fine=lava_noise(vec2(uv.x/.64,(uv.y+warp)/.19)+vec2(29.3,9.7));
 fine=mix(fine,.5,smoothstep(.07,.38,footprint));
 float skin=smoothstep(.21,.72,.56*coarse+.44*fine);
 float temp=clamp(field.y+(.5-coarse)*.19+(fine-.5)*.11,0.,1.);
 float intensity=clamp((.31+.28*temp)*mix(.53,1.08,skin),0.,.62);
 vec3 hue=mix(vec3(1.,.075,.008),vec3(1.,.38,.043),smoothstep(.42,.93,temp));
 float y=lava_photometric_luminance(1000.+250.*temp)*(intensity/.62)*clamp(field.x,0.,1.);
 return hue*(y/max(dot(hue,THERMAL_LUMA),.00001));
}
