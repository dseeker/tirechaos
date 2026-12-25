shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D snow_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 world_p;
varying vec3 world_n;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
// Global physical metres, slope/aspect rather than a painted linear snow lane.
// This is an art placeholder, not satellite colour or invented microgeometry.
vec3 project_color(sampler2D tx,vec3 p,vec3 w){return texture(tx,p.zy).rgb*w.x+texture(tx,p.xz).rgb*w.y+texture(tx,p.xy).rgb*w.z;}
void fragment(){
 vec3 n=normalize(world_n);vec3 w=pow(abs(n),vec3(3.0));w/=max(w.x+w.y+w.z,0.001);
 float rock=smoothstep(0.18,0.50,1.0-n.y);float exposed=rock*0.9;
 float altitude=world_p.y+5000.0;
 exposed=max(exposed,0.35*(1.0-smoothstep(5550.0,6250.0,altitude)));
 vec3 snow=project_color(snow_albedo,world_p/4.0,w);
 vec3 stone=project_color(rock_albedo,world_p/5.5,w);
 ALBEDO=mix(snow,stone,exposed);
 ROUGHNESS=mix(project_color(snow_roughness,world_p/4.0,w).r,project_color(rock_roughness,world_p/5.5,w).r,exposed);
 // Triplanar small projected normal perturbations in world space.
 vec2 sx=mix(texture(snow_normal,world_p.zy/4.0).xy,texture(rock_normal,world_p.zy/5.5).xy,exposed)*2.0-1.0;
 vec2 sy=mix(texture(snow_normal,world_p.xz/4.0).xy,texture(rock_normal,world_p.xz/5.5).xy,exposed)*2.0-1.0;
 vec2 sz=mix(texture(snow_normal,world_p.xy/4.0).xy,texture(rock_normal,world_p.xy/5.5).xy,exposed)*2.0-1.0;
 vec3 perturb=vec3(0,sx.y,sx.x)*w.x+vec3(sy.x,0,sy.y)*w.y+vec3(sz.x,sz.y,0)*w.z;
 perturb-=n*dot(perturb,n);
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*0.32),0.0)).xyz);
 SPECULAR=0.30;
}
