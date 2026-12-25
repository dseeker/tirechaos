// Independent opt-in regional lithofacies. The four weights are a partition
// of unity over the real terrain, not sequential diffuse tints. Period-free
// warped kilometre-scale domains, hill slope, altitude and real lava SDF.
uniform bool caldera_lithofacies=false;
float lith_hash(vec2 p){uint h=(uint(int(p.x)+4096)*73856093u)^(uint(int(p.y)+4096)*19349663u);h^=h>>13u;h*=1274126177u;return float(h&65535u)/65535.0;}
float lith_noise(vec2 p){vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);return mix(mix(lith_hash(i),lith_hash(i+vec2(1,0)),f.x),mix(lith_hash(i+vec2(0,1)),lith_hash(i+vec2(1,1)),f.x),f.y);}
vec4 lith_weights(vec3 wp,vec3 wn,float hazard){
 vec2 p=wp.xz;
 vec2 drift=vec2(lith_noise(p/283.0+vec2(12.,38.)),lith_noise(p/317.0+vec2(31.,9.)))-.5;
 vec2 warp=p+drift*245.0;
 float broad=lith_noise(warp/360.0)*.62+lith_noise(warp/117.0+vec2(7.7,11.3))*.38;
 float weather=lith_noise(warp/249.0+vec2(27.5,4.7))*.68+lith_noise(p/67.0+vec2(90.4,8.0))*.32;
 float high=smoothstep(90.0,720.0,wp.y);
 float slope=1.0-abs(normalize(wn).y);
 float fresh=1.0-smoothstep(8.0,52.0,hazard);
 float exposed=clamp(smoothstep(.087,.38,slope+(broad-.5)*.11)*.86+fresh*.82,0.0,1.0);
 float scoria=smoothstep(.38,.67,broad+.12*high)*(1.0-exposed)*(.88-.28*fresh);
 float ash=smoothstep(.41,.70,weather+.10*(1.0-high))*(1.0-exposed-scoria)*(1.0-fresh)*.91;
 return vec4(max(0.0,1.0-exposed-scoria-ash),exposed,scoria,ash);
}
// Linear-reflectance grade per measured scan: retain grain and cracks, not
// monochrome painting. Neutral cooled flows, dark fractured rock, weathered
// orange-brown oxidized rubble, matte pale dust; no emission on dry terrain.
vec3 lith_albedo(vec3 a,vec3 b,vec3 c,vec3 d,vec4 w){
 vec3 l=vec3(.2126,.7152,.0722);
 a=mix(a,dot(a,l)*vec3(.85,.94,1.05),.66)*.48;
 b=mix(b,dot(b,l)*vec3(.93,1.00,1.07),.53)*1.80;
 c=mix(c,dot(c,l)*vec3(1.13,.77,.48),.50)*.56;
 d=mix(d,dot(d,l)*vec3(1.05,1.03,1.02),.72)*1.06;
 return a*w.x+b*w.y+c*w.z+d*w.w;
}
