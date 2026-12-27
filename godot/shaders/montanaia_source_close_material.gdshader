shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Original surveyed source UV and photo remain the base. Close-only licensed
// ground PBR scan microdetail is appearance, NOT measured new terrain geometry.
uniform sampler2D original_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D ground_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ground_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ground_roughness:repeat_enable,filter_linear_mipmap;
varying vec3 world_p;
varying vec3 world_n;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
vec2 offset2(vec2 p){return vec2(hash(p+vec2(8.7,2.1)),hash(p+vec2(31.3,17.2)))*19.;}
vec3 micro_color(sampler2D tex,vec2 uv,bool coarse){
 vec2 p=uv*.58;vec2 c=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 vec2 dx=dFdx(uv),dy=dFdy(uv);
 vec2 q0=uv+offset2(c),q1=uv+offset2(c+vec2(1.,0.)),q2=uv+offset2(c+vec2(0.,1.)),q3=uv+offset2(c+vec2(1.));
 vec3 a,b,d,e;
 if(coarse){a=textureLod(tex,q0,5.5).rgb;b=textureLod(tex,q1,5.5).rgb;d=textureLod(tex,q2,5.5).rgb;e=textureLod(tex,q3,5.5).rgb;}
 else{a=textureGrad(tex,q0,dx,dy).rgb;b=textureGrad(tex,q1,dx,dy).rgb;d=textureGrad(tex,q2,dx,dy).rgb;e=textureGrad(tex,q3,dx,dy).rgb;}
 return mix(mix(a,b,f.x),mix(d,e,f.x),f.y);
}
vec3 micro_normal(sampler2D tex,vec2 uv,bool coarse){
 vec2 p=uv*.58;vec2 c=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 vec2 dx=dFdx(uv),dy=dFdy(uv);
 vec2 q0=uv+offset2(c),q1=uv+offset2(c+vec2(1.,0.)),q2=uv+offset2(c+vec2(0.,1.)),q3=uv+offset2(c+vec2(1.));
 vec3 a,b,d,e;
 if(coarse){a=textureLod(tex,q0,5.5).rgb;b=textureLod(tex,q1,5.5).rgb;d=textureLod(tex,q2,5.5).rgb;e=textureLod(tex,q3,5.5).rgb;}
 else{a=textureGrad(tex,q0,dx,dy).rgb;b=textureGrad(tex,q1,dx,dy).rgb;d=textureGrad(tex,q2,dx,dy).rgb;e=textureGrad(tex,q3,dx,dy).rgb;}
 return mix(mix(a,b,f.x),mix(d,e,f.x),f.y);
}
vec3 micro_rough(sampler2D tex,vec2 uv,bool coarse){
 vec2 p=uv*.58;vec2 c=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 vec2 dx=dFdx(uv),dy=dFdy(uv);
 vec2 q0=uv+offset2(c),q1=uv+offset2(c+vec2(1.,0.)),q2=uv+offset2(c+vec2(0.,1.)),q3=uv+offset2(c+vec2(1.));
 vec3 a,b,d,e;
 if(coarse){a=textureLod(tex,q0,5.5).rgb;b=textureLod(tex,q1,5.5).rgb;d=textureLod(tex,q2,5.5).rgb;e=textureLod(tex,q3,5.5).rgb;}
 else{a=textureGrad(tex,q0,dx,dy).rgb;b=textureGrad(tex,q1,dx,dy).rgb;d=textureGrad(tex,q2,dx,dy).rgb;e=textureGrad(tex,q3,dx,dy).rgb;}
 return mix(mix(a,b,f.x),mix(d,e,f.x),f.y);
}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec3 n=normalize(world_n);
 vec3 atlas=texture(original_photo,UV).rgb;
 ALBEDO=atlas;METALLIC=0.;ROUGHNESS=.95;
 float distance_m=length(CAMERA_POSITION_WORLD-world_p);
 float fade=1.-smoothstep(8.,45.,distance_m);
 if(fade>.001){
   vec3 w=pow(abs(n),vec3(3.5));w/=max(dot(w,vec3(1.)),.001);
   vec3 p=world_p/1.35;
   vec2 x=p.zy,y=p.xz,z=p.xy;
   const vec3 L=vec3(.2126,.7152,.0722);
   vec3 fine=micro_color(ground_albedo,x,false)*w.x+micro_color(ground_albedo,y,false)*w.y+micro_color(ground_albedo,z,false)*w.z;
   vec3 coarse=micro_color(ground_albedo,x,true)*w.x+micro_color(ground_albedo,y,true)*w.y+micro_color(ground_albedo,z,true)*w.z;
   // Actual photo contains original broad lighting; never replace it with a
   // repeated generic world texture. Transfer bounded relative microcontrast.
   float relative=clamp(dot(fine,L)/max(dot(coarse,L),.012),.60,1.48);
   float green=atlas.g-max(atlas.r,atlas.b);
   float rock=1.-smoothstep(.008,.045,green);
   ALBEDO=atlas*mix(1.,relative,fade*mix(.33,.68,rock));
   vec2 nx=micro_normal(ground_normal,x,false).rg*2.-1.,ny=micro_normal(ground_normal,y,false).rg*2.-1.,nz=micro_normal(ground_normal,z,false).rg*2.-1.;
   vec3 perturb=vec3(0.,nx.y,nx.x*sign(n.x))*w.x+vec3(ny.x,0.,ny.y)*w.y+vec3(nz.x*sign(n.z),nz.y,0.)*w.z;
   perturb-=n*dot(perturb,n);
   NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*fade*mix(.19,.34,rock)),0.)).xyz);
   float r=micro_rough(ground_roughness,x,false).r*w.x+micro_rough(ground_roughness,y,false).r*w.y+micro_rough(ground_roughness,z,false).r*w.z;
   ROUGHNESS=mix(.95,clamp(r,.76,.98),fade*.28);
 }
}
