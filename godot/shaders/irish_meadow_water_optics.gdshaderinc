// The actual opaque terrain/objects already rendered in this viewport.
// Godot captures once before transparent geometry. Never read a second water
// surface or add a synthetic seabed colour. The actual depth buffer guards
// against displaced foreground pixels; physical bathymetry bounds the path.
// Native Forward+ and Compatibility differ in NDC depth convention.
// Artist-calibrated Beer-Lambert clear/peaty freshwater coefficients are not
// measurements of a surveyed Irish water body.
uniform sampler2D meadow_opaque_screen:hint_screen_texture,repeat_disable,filter_linear;
uniform sampler2D meadow_opaque_depth:hint_depth_texture,repeat_disable,filter_nearest;
vec3 meadow_world_depth(vec2 uv,mat4 inv_proj){
 float d=texture(meadow_opaque_depth,uv).r;
 #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 vec3 ndc=vec3(uv*2.0-1.0,d*2.0-1.0);
 #else
 vec3 ndc=vec3(uv*2.0-1.0,d);
 #endif
 vec4 view=inv_proj*vec4(ndc,1.0);
 return view.xyz/max(abs(view.w),.00001)*sign(view.w);
}
vec3 meadow_screen_to_linear(vec3 c){
 #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 return mix(c/12.92,pow(max((c+.055)/1.055,vec3(0.0)),vec3(2.4)),step(vec3(.04045),c));
 #else
 return c;
 #endif
}
vec3 meadow_linear_to_screen(vec3 c){
 #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 c=max(c,vec3(0.0));
 return mix(c*12.92,1.055*pow(c,vec3(1.0/2.4))-.055,step(vec3(.0031308),c));
 #else
 return c;
 #endif
}
vec3 meadow_transmission(float depth,float cos_theta,vec3 absorption){
 float path=clamp(depth/max(cos_theta,.18),.0,2.8);
 return exp(-absorption*path);
}
// Return actual submerged optical contribution in linear colour and a
// validity witness. Alpha=0 means the framebuffer must provide the real
// underlying colour by transparent blending; not a fabricated ground colour.
vec4 meadow_actual_bed(vec2 uv,vec3 water_view,vec3 world_normal,float depth,float cos_theta,mat4 view_matrix,mat4 inv_proj,mat4 inv_view_matrix,vec3 absorption,vec3 scatter){
 vec3 behind=meadow_world_depth(uv,inv_proj);
 vec3 water_world=(inv_view_matrix*vec4(water_view,1.0)).xyz;
 vec3 behind_world=(inv_view_matrix*vec4(behind,1.0)).xyz;
 vec3 trans=meadow_transmission(depth,cos_theta,absorption);
 bool valid=behind.z<water_view.z-.001 && behind_world.y<=water_world.y+.035;
 if(!valid)return vec4(scatter*(1.0-trans),0.0);
 vec3 flat_v=(view_matrix*vec4(0.,1.,0.,0.)).xyz;
 vec3 normal_v=(view_matrix*vec4(world_normal,0.)).xyz;
 vec2 distortion=(normal_v-flat_v).xy*min(depth/max(cos_theta,.22)*.055,.035);
 vec2 refr_uv=clamp(uv+distortion,vec2(.002),vec2(.998));
 vec3 refr_hit=meadow_world_depth(refr_uv,inv_proj);
 vec3 hit_world=(inv_view_matrix*vec4(refr_hit,1.0)).xyz;
 if(refr_hit.z>=water_view.z-.001 || hit_world.y>water_world.y+.035 || abs(refr_hit.z-behind.z)>max(.16,depth*2.0))refr_uv=uv;
 vec3 scene=meadow_screen_to_linear(texture(meadow_opaque_screen,refr_uv).rgb);
 return vec4(scene*trans+scatter*(1.0-trans),1.0);
}
// Physically motivated transparent fallback for a screen/depth-invalid
// pixel: uncoloured scalar transmission of the real framebuffer.
float meadow_fallback_opacity(float depth,float cos_theta,vec3 absorption,float reflectance){
 vec3 trans=meadow_transmission(depth,cos_theta,absorption);
 return clamp(1.0-(1.0-reflectance)*dot(trans,vec3(.2126,.7152,.0722)),.02,1.0);
}
