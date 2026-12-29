// Actual registered 2023 swissALTI3D .5m minus existing 2m normal.
// Local metric source correction, not repeating artistic texture / height.
uniform sampler2D swiss_local_normal_delta : repeat_disable, filter_linear_mipmap;
vec3 swiss_local_residual_normal(vec3 prior, vec3 source_world_pos, vec3 cover, float far_m){
 vec2 uv=(source_world_pos.xz-vec2(-500.0,360.0))/200.0;
 vec2 dx=dFdx(uv); vec2 dy=dFdy(uv);
 if(any(lessThanEqual(uv,vec2(0.0)))||any(greaterThanEqual(uv,vec2(1.0)))||far_m>=1.0||cover.y<=.20||cover.x>=1.0)return prior;
 vec4 delta=textureGrad(swiss_local_normal_delta,uv,dx,dy);
 // Reapply exact analytic edge guard: coarse filtering must not leak
 // an interior mip weight into the authored 12m metric source seam.
 vec2 edge_m=min(uv,vec2(1.0)-uv)*200.0;
 float edge=smoothstep(.25,12.25,min(edge_m.x,edge_m.y));
 float weight=min(delta.a,edge)*smoothstep(.20,.75,cover.y)*(1.0-cover.x)*(1.0-far_m);
 if(weight<=0.0)return prior;
 return normalize(prior+delta.xyz*weight);
}
