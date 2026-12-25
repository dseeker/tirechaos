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
void fragment(){
 vec2 p=UV*2.0-1.0;
 float cloud=max(max(puff(p,vec2(-.24,.08),.70),puff(p,vec2(.31,-.14),.65)),puff(p,vec2(.04,.31),.64));
 cloud=max(cloud,puff(p,vec2(-.08,-.32),.58));
 float wisps=0.82+0.18*sin(p.x*19.0+p.y*11.0)*sin(p.y*18.0-p.x*9.0);
 float edge=1.0-smoothstep(.70,1.0,length(p));
 ALBEDO=tint.rgb*mix(.52,1.06,smoothstep(-.8,.85,-p.y));
 ALPHA=clamp(cloud*wisps*edge*tint.a,0.0,1.0);
}
