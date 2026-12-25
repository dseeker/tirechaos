// Shared visual-only Irish landcover and anti-repeat sampling coordinates.
// Existing earth exposure and slope determine soil; no physics parameters.
// Bounded arithmetic hash, no screen-space noise or time-dependent pixels.
float turf_hash(vec2 p){
 vec3 q=fract(vec3(p.x,p.y,p.x)*.1031);
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float turf_noise(vec2 p){
 vec2 i=floor(p),f=fract(p);
 f=f*f*(3.0-2.0*f);
 return mix(mix(turf_hash(i),turf_hash(i+vec2(1,0)),f.x),mix(turf_hash(i+vec2(0,1)),turf_hash(i+vec2(1,1)),f.x),f.y);
}
vec4 turf_weights(vec2 p,vec3 n){
 float field=.71*turf_noise(p*.036)+.29*turf_noise(p*.092+vec2(4.0,12.0));
 float patch=.57*turf_noise(p*.31+vec2(7.5,2.1))+.43*turf_noise(p*.69+vec2(2.0,9.0));
 // Same signed-world exposure pattern as MountainWorld.earth_exposure;
 // organic macro/edge variation changes appearance only.
 float exposed=.5+.21*sin(p.x*.19+p.y*.28)+.15*sin(p.x*.43-p.y*.17)+.14*cos(p.x*.08+p.y*.14);
 float slope=1.0-abs(n.y);
 float dirt=max(.52*smoothstep(.70,.94,exposed+.12*(patch-.5)),.72*smoothstep(.16,.42,slope));
 float mixed_grass=clamp(.16+.27*smoothstep(.30,.75,field)+.12*(patch-.5),.10,.44);
 float sparse=.30*smoothstep(.64,.89,patch*.62+exposed*.38)*(1.0-dirt);
 return vec4(field,mixed_grass,sparse,dirt);
}
mat2 turf_rotation(){
 return mat2(vec2(.743145,.669131),vec2(-.669131,.743145));
}
float turf_detile(vec2 p){
 return smoothstep(.16,.84,turf_noise(p*.29+vec2(11.0,4.0)));
}
// Both physical ground and distant backdrop use exactly the same base
// color treatment; only relief detail/normal strength fades with distance.
vec3 turf_grade(vec3 c,float field,bool web){
 float l=dot(c,vec3(.2126,.7152,.0722));
 // Compatibility irradiance is non-photometric; keep the calibrated
 // source-color response while avoiding its previous purple bias.
 if(web) return mix(c,vec3(l),.32)*vec3(.90,.84,.97)*mix(.60,.82,field);
 return mix(c,vec3(l),.18)*mix(.91,1.02,field);
}

// Godot imports normal maps as RG-compressed where available. Reconstruct
// a positive tangent-space hemisphere instead of relying on stored blue
// surviving platform-specific texture compression.
vec3 turf_normal(vec3 encoded){
 vec2 xy=encoded.xy*2.0-1.0;
 xy*=min(1.0,.999/max(length(xy),.001));
 return vec3(xy,sqrt(max(.001,1.0-dot(xy,xy))));
}
