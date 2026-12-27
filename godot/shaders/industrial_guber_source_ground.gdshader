shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Exact regional source chroma and green role, not aerial irradiance.
uniform sampler2D macro_data:repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_rough:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_rough:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D quarry_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D quarry_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D quarry_arm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform float quarry_scale_m=1.8;
varying vec3 wp;
varying vec3 wn;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
vec3 tri_sample(sampler2D t,vec3 p,vec3 w){return texture(t,p.zy).rgb*w.x+texture(t,p.xz).rgb*w.y+texture(t,p.xy).rgb*w.z;}
void fragment(){
 vec3 n=normalize(wn);vec2 p=wp.xz;
 vec4 photo=texture(macro_data,clamp((p-vec2(-220.,-350.))/vec2(770.,700.),vec2(0.),vec2(1.)));
 // The slope is computed from actual sampled DTM triangle geometry. No
 // invented displacement or aerial shadow is used as intrinsic reflectance.
 float vegetation=photo.a;float steep=smoothstep(.15,.55,1.-max(0.,n.y));
 float rock=steep*(1.-vegetation*.46);
 float grass=vegetation*(1.-rock);
 vec3 weights=pow(abs(n),vec3(3.));weights/=max(.0001,dot(weights,vec3(1.)));
 vec3 uv=wp/quarry_scale_m;
 // A second physically sized source sample reduces obvious texture repetition.
 float phase=.5+.5*sin(p.x*.037+p.y*.021)*sin(p.y*.029-p.x*.018);
 vec3 qcol=mix(tri_sample(quarry_color,uv,weights),tri_sample(quarry_color,uv+vec3(.371,.632,.519),weights),phase*.58);
 vec3 qarm=mix(tri_sample(quarry_arm,uv,weights),tri_sample(quarry_arm,uv+vec3(.371,.632,.519),weights),phase*.58);
 vec3 gravel=texture(gravel_color,p/1.5).rgb*.74;
 vec3 turf=texture(grass_color,p/2.0).rgb;
 vec3 col=mix(mix(gravel,qcol,rock),turf,grass);
 vec3 ratio=.35+1.45*photo.rgb;
 vec3 k=vec3(.2126,.7152,.0722);vec3 tinted=col*(vec3(1.)+.50*(ratio-vec3(1.)));
 col=tinted*(dot(col,k)/max(.00001,dot(tinted,k)));
 float d=length(max(max(vec2(-20.,-38.)-p,p-vec2(320.,38.)),vec2(0.)));
 float transition=smoothstep(0.,22.,d);
 col=mix(gravel*.87,col,transition);
 vec2 a=texture(quarry_normal,uv.zy).xy*2.-1.;vec2 b=texture(quarry_normal,uv.xz).xy*2.-1.;vec2 c=texture(quarry_normal,uv.xy).xy*2.-1.;
 vec3 qb=vec3(0.,a.y,a.x)*weights.x+vec3(b.x,0.,b.y)*weights.y+vec3(c.x,c.y,0.)*weights.z;
 vec2 gg=texture(gravel_normal,p/1.5).xy*2.-1.;vec2 gr=texture(grass_normal,p/2.).xy*2.-1.;
 vec3 bump=mix(mix(vec3(gg.x,0.,gg.y),qb,rock),vec3(gr.x,0.,gr.y),grass);
 bump=mix(vec3(gg.x,0.,gg.y),bump,transition);bump-=n*dot(bump,n);
 float far_detail=smoothstep(120.,290.,length(VERTEX));
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+bump*.49*(1.-far_detail)),0.)).xyz);
 float rough=mix(mix(texture(gravel_rough,p/1.5).r,qarm.g,rock),texture(grass_rough,p/2.).r,grass);
 ROUGHNESS=clamp(rough,.64,.98);METALLIC=0.;SPECULAR=.21;
 AO=mix(1.,qarm.r,rock*.65);ALBEDO=max(col,vec3(.012));
}
