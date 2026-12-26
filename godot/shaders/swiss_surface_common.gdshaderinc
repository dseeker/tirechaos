uniform bool swiss_photo_macro_enabled=false;
uniform sampler2D swiss_photo_macro:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform float swiss_photo_reference_luma=.154;
uniform vec4 swiss_photo_bounds=vec4(-4960.,-5280.,10240.,10240.);
uniform bool swiss_visual_grade=true;
uniform bool swiss_village_realist=false;
float swiss_hash(vec2 p){
 vec3 q=fract(vec3(p.x,p.y,p.x)*.1031);
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float swiss_noise(vec2 p){
 vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(swiss_hash(i),swiss_hash(i+vec2(1,0)),f.x),mix(swiss_hash(i+vec2(0,1)),swiss_hash(i+vec2(1,1)),f.x),f.y);
}
vec3 swiss_cover(vec3 p,vec3 n){
 float altitude=p.y+1000.0;
 float snowline=2100.0+90.0*sin(p.x*.004+p.z*.003)+70.0*cos(p.z*.006-p.x*.003);
 float snow=smoothstep(snowline-120.0,snowline+160.0,altitude);
 float cliff=smoothstep(.15,.43,1.0-n.y);
 float exposed=cliff*.9;
 float macro=swiss_noise(p.xz*.011)*.55+swiss_noise(p.xz*.003)*.45;
 if (!swiss_visual_grade) {
  float edge=clamp(snow*(1.0-exposed)+.14*(macro-.5)*snow,0.0,1.0);
  float stone=clamp(exposed+.19*smoothstep(.6,.9,macro)*(1.0-edge),0.0,1.0-edge);
  return vec3(edge,stone,1.0-edge-stone);
 }
 // Visual cover respects the existing actual altitude/slope surface
 // classifier; rock is revealed on steep faces, snow remains on mellow
 // upper slopes, while small wind-scoured mixtures soften boundaries.
 float rocky=smoothstep(.17,.37,1.0-clamp(n.y,0.0,1.0));
 float scoured=clamp(length(n.xz)*(.42+.35*macro),0.0,.38);
 float edge=clamp(snow*(1.0-rocky)*(1.0-.45*scoured)+.08*(macro-.5)*snow,0.0,1.0);
 float exposed_patch=smoothstep(.39,.73,swiss_noise(p.xz*.014+p.y*.021)*.57+swiss_noise(p.xz*.005)*.43);
 float hillside_outcrop=swiss_village_realist ? smoothstep(.08,.27,1.0-n.y)*exposed_patch*.36:0.0;
 float stone=clamp(rocky+.14*smoothstep(.58,.88,macro)*(1.0-edge)+scoured*snow*.20+hillside_outcrop*(1.0-edge),0.0,1.0-edge);
 return vec3(edge,stone,1.0-edge-stone);
}
mat2 swiss_rot(){return mat2(vec2(.743,.669),vec2(-.669,.743));}
vec3 swiss_detail(sampler2D tx,vec2 p,float scale,float blend,float far_m){
 vec2 uv=p/scale;
 vec2 v=swiss_rot()*uv*.77+vec2(.31,.67);
 float widen=1.0+3.0*far_m;
 vec3 c=mix(textureGrad(tx,uv,dFdx(uv)*widen,dFdy(uv)*widen).rgb,
 textureGrad(tx,v,dFdx(v)*widen,dFdy(v)*widen).rgb,blend);
 // Distant cells represent area-averaged landcover, not giant tiles.
 return mix(c,textureLod(tx,vec2(.5,.5),16.0).rgb,far_m*.92);
}



// Macro tint from an actual second meadow photograph, retaining only
// low-frequency reflectance. Two rotated meter-scale samples avoid tiles.
vec3 swiss_meadow_photographic(sampler2D tx,vec2 p,vec3 short_grass,float blend,float far_m){
 vec2 a=p/11.0,b=swiss_rot()*p/17.0+vec2(.17,.61);
 vec3 macro=mix(textureLod(tx,a,3.0).rgb,textureLod(tx,b,3.0).rgb,.5);
 vec3 avg=textureLod(tx,vec2(.5),16.0).rgb;
 float rel=clamp(dot(macro,vec3(.2126,.7152,.0722))/max(.02,dot(avg,vec3(.2126,.7152,.0722))),.65,1.35);
 vec3 leaf=swiss_detail(tx,p,1.8,blend,far_m);
 return mix(short_grass,leaf,.32*(1.0-far_m))*mix(1.0,rel,.58);
}

// Natural, muted alpine palette in the shader's working scene color;
// original credited scans remain unmodified. Keep distinct cool snow,
// weathered gray rock and lower deep olive meadow instead of pastel beige.
vec3 swiss_palette(vec3 snow,vec3 rock,vec3 grass,vec3 c,vec3 p,vec3 n){
 float tone=mix(.73,1.04,swiss_noise(p.xz*.018)*.55+swiss_noise(p.xz*.002)*.45);
 if(!swiss_visual_grade)return (snow*c.x*vec3(.80,.83,.86)+rock*c.y+grass*c.z*vec3(.62,.72,.56))*tone;
 vec3 k=vec3(.2126,.7152,.0722);
 float macro=swiss_noise(p.xz*.006+vec2(p.y*.002,-p.y*.003));
 float bedding=swiss_noise(vec2(p.x*.012+p.y*.021,p.z*.011-p.y*.008));
 float snow_l=dot(snow,k),rock_l=dot(rock,k),grass_l=dot(grass,k);
 vec3 snow_c=mix(snow,snow_l*vec3(.91,.97,1.0),.65)*mix(.72,.93,macro);
 vec3 rock_c=mix(rock,rock_l*vec3(.80,.86,.88),.86)*mix(.36,.66,bedding);
 // Ground between real tree stands exhibits natural canopy litter,
 // darker sheltered pockets, and sunlit meadow, all in world metres.
 float open_patch=swiss_noise(p.xz*.011)*.64+swiss_noise(p.xz*.0027)*.36;
 float forest_pocket=smoothstep(.43,.73,sin(p.x*.015+cos(p.z*.011))*cos(p.z*.013)*.5+.5);
 forest_pocket*=smoothstep(1050.,1180.,p.y+1000.)*(1.0-smoothstep(1940.,2120.,p.y+1000.))*smoothstep(.72,.86,n.y);
 vec3 meadow=mix(grass,grass_l*vec3(.70,.80,.52),.58)*mix(.67,.83,open_patch);
 vec3 sheltered=grass_l*vec3(.38,.47,.29)*mix(.48,.75,macro);
 vec3 grass_c=mix(meadow,sheltered,forest_pocket*.24);
 // Visible broad terrain shading accentuates existing surveyed facets
 // without adding artificial relief or changing any collision normals.
 float exposure=mix(.82,1.04,smoothstep(.13,.88,macro));
 return (snow_c*c.x+rock_c*c.y+grass_c*c.z)*exposure;
}

// Texture normal perturbation in world tangent plane. Rock scan is
// genuinely projected on three actual surveyed face orientations.
vec3 swiss_rock_perturb(sampler2D tx,vec3 p,vec3 n){
 vec3 w=pow(abs(n),vec3(3.0));w/=max(.001,w.x+w.y+w.z);
 vec2 a=texture(tx,p.zy/4.5).xy*2.0-1.0;
 vec2 b=texture(tx,p.xz/4.5).xy*2.0-1.0;
 vec2 c=texture(tx,p.xy/4.5).xy*2.0-1.0;
 vec3 q=vec3(0,a.y,a.x)*w.x+vec3(b.x,0,b.y)*w.y+vec3(c.x,c.y,0)*w.z;
 return q-n*dot(q,n);
}

// Actual co-registered summer orthophoto carries some baked light/shadows,
// so transfer bounded low-frequency color, not raw photographed light.
// Close scan microtexture retains PBR, steep projected cliffs and authored
// snow are protected, and domain edges fade into the original material.
vec3 swiss_apply_photo(vec3 base,vec3 p,vec3 n,vec3 cover,float far_m){
 if(!swiss_photo_macro_enabled)return base;
 vec2 uv=(p.xz-swiss_photo_bounds.xy)/swiss_photo_bounds.zw;
 if(any(lessThan(uv,vec2(0.0)))||any(greaterThan(uv,vec2(1.0))))return base;
 float domain_edge=min(min(uv.x,1.0-uv.x),min(uv.y,1.0-uv.y));
 float domain_fade=smoothstep(0.0,.015,domain_edge);
 vec3 photo=texture(swiss_photo_macro,uv).rgb;
 vec3 k=vec3(.2126,.7152,.0722);
 float lum=dot(photo,k);
 float base_l=dot(base,k);
 // Photo brightness is not an intrinsic BRDF property. Keep shadow contrast
 // deliberately bounded and normalize hue to avoid flattening directional light.
 vec3 chroma=clamp(photo/max(swiss_photo_reference_luma*.20,lum),vec3(.54),vec3(1.58));
 chroma/=max(.1,dot(chroma,k));
 float target_l=base_l*clamp(mix(1.0,lum/max(.05,swiss_photo_reference_luma),.65),.58,1.42);
 vec3 photo_tint=chroma*target_l;
 float projected=smoothstep(.22,.74,n.y);
 float snow_guard=mix(1.0,.12,smoothstep(.12,.78,cover.x));
 float strength=mix(.28,.78,far_m)*domain_fade*projected*snow_guard*smoothstep(swiss_photo_reference_luma*.12,swiss_photo_reference_luma*.42,lum);
 return mix(base,photo_tint,strength);
}
