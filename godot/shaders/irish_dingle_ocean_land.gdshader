shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D green_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leafy_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D observed_medium_roles:filter_linear_mipmap,repeat_disable;
uniform sampler2D observed_macro_chroma:filter_linear_mipmap,repeat_disable;
uniform bool observed_macro_enabled=false;
uniform sampler2D ocean_source_mask:filter_nearest,repeat_disable;
uniform vec2 source_origin_xz=vec2(-30230.,-20070.);
uniform vec2 source_size=vec2(926.,806.);
uniform float source_step=40.;
varying vec3 p;
float visual_curvature(vec2 xz){
 float r=length(xz);
 // Smoothly preserve measured local/collar edge exactly; authored far
 // earth curvature approaches the spherical small-angle solution.
 return r*r/12742000.*smoothstep(500.,2000.,r);
}
void vertex(){
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 VERTEX.y-=visual_curvature(wp.xz);
 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
// Premultiplied measured source chroma data, not a source_color sampler.
// Preserve the current physical PBR albedo luminance exactly and transfer
// confidence-weighted chroma only, so aerial direct sunlight or shadow does
// not become fake diffuse lighting. Unsupported samples remain unchanged.
vec3 measured_chroma(vec3 base,vec2 uv,float strength){
 if(!observed_macro_enabled||any(lessThan(uv,vec2(0.)))||any(greaterThan(uv,vec2(1.))))return base;
 vec4 sample_data=texture(observed_macro_chroma,uv);
 float confidence=sample_data.a;
 if(confidence<.003)return base;
 vec3 y=vec3(.2126,.7152,.0722);
 vec3 observed=sample_data.rgb*2./max(confidence,.003);
 observed/=max(dot(observed,y),.0001);
 vec3 candidate=observed*dot(base,y);
 return mix(base,candidate,clamp(confidence*strength,0.,1.));
}
void fragment(){
 vec2 sample_uv=((p.xz-source_origin_xz)/source_step+vec2(.5))/source_size;
 vec3 water_mask=texture(ocean_source_mask,sample_uv).rgb;
 // Actual Copernicus WBM class1 ocean, explicit support channel.
 // Unknown is not rendered as invented land or water.
 if(water_mask.g<.5||water_mask.r>.5){discard;}
 vec2 u=(p.xz-vec2(-1230.,-1470.))/vec2(2000.,3000.);
 float in_bounds=step(0.,u.x)*step(0.,u.y)*step(u.x,1.)*step(u.y,1.);
 vec3 role=texture(observed_medium_roles,u).rgb;
 float valid=in_bounds*smoothstep(.25,.95,role.b);
 float dry=mix(.055,mix(.055,.37,role.r),valid);
 float brightness=mix(1.,mix(.65,1.35,role.g),valid);
 vec3 land=mix(textureLod(green_color,p.xz/1.6,6.).rgb,textureLod(leafy_color,p.xz/2.,6.).rgb,dry)*brightness;
 // Freshwater classification retained; no inferred lake surface geometry.
 land=measured_chroma(land,u,.82);
 ALBEDO=mix(land,vec3(.035,.095,.13),water_mask.b);
 ROUGHNESS=mix(.96,.27,water_mask.b);
 SPECULAR=mix(.2,.52,water_mask.b);
}
