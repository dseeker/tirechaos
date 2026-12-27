shader_type spatial;
render_mode unshaded,cull_disabled,blend_mix,depth_draw_never,shadows_disabled;
varying vec4 tint;
varying float seed;
void vertex(){
 tint=COLOR;seed=INSTANCE_CUSTOM.w;
 vec3 dimensions=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
 // World-space particle flow comes from actual solver-driven ejection;
 // project it into the current camera plane even as the lens cuts.
 vec3 direction=INSTANCE_CUSTOM.xyz*2.-1.;
 vec2 flow=(VIEW_MATRIX*vec4(direction,0.)).xy;
 if(dot(flow,flow)<.00001){flow=vec2(1.,0.);}
 flow=normalize(flow);vec2 across=vec2(-flow.y,flow.x);
 MODELVIEW_MATRIX=mat4(vec4(flow*dimensions.x,0.,0.),vec4(across*dimensions.y,0.,0.),vec4(0.,0.,dimensions.z,0.),VIEW_MATRIX*MODEL_MATRIX[3]);
}
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float cloud_noise(vec2 p){
 vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.-2.*f);
 return mix(mix(hash2(i),hash2(i+vec2(1.,0.)),u.x),mix(hash2(i+vec2(0.,1.)),hash2(i+vec2(1.,1.)),u.x),u.y);
}
void fragment(){
 vec2 p=UV*2.-1.;float radial=dot(p,p);
 vec2 field=p*vec2(4.,2.8)+vec2(seed*31.7,seed*13.9);
 float roughness=.60*cloud_noise(field)+.27*cloud_noise(field*2.15)+.13*cloud_noise(field*4.3);
 // Diffuse, overlapping fine particulate wisps; no lump silhouettes or
 // opaque geometry. Authored source-toned tint, no in-situ dust claim.
 float soften=exp(-radial*2.6)*(1.-smoothstep(.64,1.,sqrt(radial)));
 float density=soften*mix(.48,1.,smoothstep(.17,.82,roughness));
 ALBEDO=tint.rgb*mix(.83,1.04,roughness);
 ALPHA=clamp(density*tint.a,0.,.55);
}
