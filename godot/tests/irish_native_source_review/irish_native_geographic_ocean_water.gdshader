shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx,cull_disabled;
uniform sampler2D ocean_source_mask:filter_nearest,repeat_disable;
uniform vec2 source_origin_xz=vec2(-30230.,-20070.);
uniform vec2 source_size=vec2(926.,806.);
uniform float source_step=40.;
uniform float sea_level=-42.700755;
varying vec3 world_p;
float visual_curvature(vec2 xz){
 float r=length(xz);
 return r*r/12742000.*smoothstep(500.,2000.,r);
}
void vertex(){
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 VERTEX.y=sea_level-visual_curvature(wp.xz);
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
 vec2 sample_uv=((world_p.xz-source_origin_xz)/source_step+vec2(.5))/source_size;
 vec3 mask=texture(ocean_source_mask,sample_uv).rgb;
 if(mask.g<.5||mask.r<.5){discard;}
 // Physical authored moderate wind-wave slope, not a measured sea state.
 // Bandlimit waves by pixel footprint, retaining microscopic roughness
 // rather than aliasing subpixel geometry in the distant ocean.
 vec2 q=world_p.xz;
 float px=max(length(dFdx(q)),length(dFdy(q)));
 vec2 a=normalize(vec2(.84,-.54));vec2 b=normalize(vec2(.35,-.94));vec2 c=normalize(vec2(.97,.23));
 float wa=1.-smoothstep(15.,70.,px);float wb=1.-smoothstep(4.,25.,px);float wc=1.-smoothstep(1.5,10.,px);
 vec2 slope=.105*a*cos(dot(q,a)*.19+TIME*.73)*wa+.065*b*cos(dot(q,b)*.62+TIME*1.35)*wb+.045*c*cos(dot(q,c)*1.8+TIME*2.35)*wc;
 // Curvature slope contributes actual distant grazing orientation.
 slope-=q/6371000.;
 vec3 wn=normalize(vec3(-slope.x,1.,-slope.y));
 NORMAL=normalize((VIEW_MATRIX*vec4(wn,0.)).xyz);
 // Dark absorbing deep water; reflection dominated by existing real HDR sky.
 // Dielectric F0 approx .02 (Godot .25 specular), no metallic or post-grade.
 ALBEDO=vec3(.006,.018,.024);
 SPECULAR=.25;
 ROUGHNESS=.15+.11*(1.-wa)+.045*(1.-wb);
 METALLIC=0.;
}
