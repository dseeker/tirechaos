shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
varying vec4 tint;
void vertex(){
 tint=COLOR;
 // Actual camera-facing billboards even when a cinematic camera cuts
 // between simulation ticks; retain the mesh instance's physical size.
 vec3 dimensions=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*dimensions.x,0.0),vec4(INV_VIEW_MATRIX[1].xyz*dimensions.y,0.0),vec4(INV_VIEW_MATRIX[2].xyz*dimensions.z,0.0),MODEL_MATRIX[3]);
}
float puff(vec2 p,vec2 c,float r){return 1.0-smoothstep(r*.18,r,length(p-c));}
float powder_hash(vec2 p) {
 vec3 q=fract(vec3(p.x,p.y,p.x)*0.1031);
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float powder_noise(vec2 p){
 vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(powder_hash(i),powder_hash(i+vec2(1.0,0.0)),f.x),mix(powder_hash(i+vec2(0.0,1.0)),powder_hash(i+vec2(1.0,1.0)),f.x),f.y);
}
float powder_cloud(vec2 p) {
 return .60*powder_noise(p*4.6+vec2(3.1,-.8))+.28*powder_noise(p*11.7+vec2(-8.1,5.3))+.12*powder_noise(p*23.9+vec2(17.2,-4.7));
}
void fragment(){
 vec2 p=UV*2.0-1.0;
 float cloud=max(max(puff(p,vec2(-.24,.08),.70),puff(p,vec2(.31,-.14),.65)),puff(p,vec2(.04,.31),.64));
 cloud=max(cloud,puff(p,vec2(-.08,-.32),.58));
 float wisps=mix(.46,1.0,powder_cloud(p));
 vec2 irregular=p+vec2(powder_noise(p*4.0+vec2(3.2,2.1)),powder_noise(p*4.0+vec2(-6.8,9.3)))*.22-.11;
 float edge=1.0-smoothstep(.56,1.0,length(irregular));
 ALBEDO=tint.rgb*mix(.52,1.06,smoothstep(-.8,.85,-p.y));
 ALPHA=clamp(cloud*wisps*edge*tint.a,0.0,1.0);
}
