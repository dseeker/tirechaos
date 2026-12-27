shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx,cull_disabled;
// Actual measured 3D source topology and computed local normals. Rock PBR
// is a real licensed photographic asset, not a site-specific lithology claim.
uniform sampler2D rock_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_roughness:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex(){
 vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float r=length(p.xz);
 VERTEX.y-=r*r/12742000.*smoothstep(500.,2000.,r);
 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec3 n=normalize(wn);
 if(!FRONT_FACING)n=-n;
 vec3 w=pow(abs(n),vec3(3.));w/=max(dot(w,vec3(1.)),.001);
 vec2 uvx=wp.yz*.82,uvy=wp.xz*.82,uvz=wp.xy*.82;
 ALBEDO=texture(rock_color,uvx).rgb*w.x+texture(rock_color,uvy).rgb*w.y+texture(rock_color,uvz).rgb*w.z;
 ROUGHNESS=clamp(texture(rock_roughness,uvx).r*w.x+texture(rock_roughness,uvy).r*w.y+texture(rock_roughness,uvz).r*w.z,.61,.99);
 vec2 nx=texture(rock_normal,uvx).rg*2.-1.,ny=texture(rock_normal,uvy).rg*2.-1.,nz=texture(rock_normal,uvz).rg*2.-1.;
 vec3 pert=vec3(0.,nx.x,nx.y)*w.x+vec3(ny.x,0.,ny.y)*w.y+vec3(nz.x,nz.y,0.)*w.z;
 pert-=n*dot(pert,n);
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+pert*.42),0.)).xyz);
 SPECULAR=.29;
}
