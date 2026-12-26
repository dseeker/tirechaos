shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Independent native art profile. Geographic photo controls natural
// macro/landcover colour. Real PBR ground scans supply near surface detail.
// No invented terrain noise, stripes, synthetic palette or displacement.
uniform sampler2D whole_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D tile_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D crop_photo:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D soil_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D soil_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D soil_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D snow_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform float soil_span_m=2.0;
uniform bool soil_roughness_is_arm=false;
uniform bool rock_roughness_is_arm=false;
uniform float grass_span_m=1.6;
uniform float rock_span_m=3.0;
varying vec3 world_p;
varying vec3 world_n;
float luma(vec3 x){return dot(x,vec3(.2126,.7152,.0722));}
float border_weight(vec2 p,vec4 rect,float fade) {
 vec2 edge=min(p-rect.xy,rect.zw-p);return smoothstep(0.0,fade,min(edge.x,edge.y));
}
vec2 photo_uv(vec2 p,vec4 rect){return clamp((p-rect.xy)/(rect.zw-rect.xy),vec2(0.0),vec2(1.0));}
vec3 triplanar_rgb(sampler2D t,vec3 p,vec3 weight,float span){
 return texture(t,p.zy/span).rgb*weight.x+texture(t,p.xz/span).rgb*weight.y+texture(t,p.xy/span).rgb*weight.z;
}
float triplanar_r(sampler2D t,vec3 p,vec3 weight,float span){
 return texture(t,p.zy/span).r*weight.x+texture(t,p.xz/span).r*weight.y+texture(t,p.xy/span).r*weight.z;
}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec3 n=normalize(world_n);
 float dist=length(VERTEX);
 vec2 p=world_p.xz;
 vec4 whole=vec4(-4960.0,-5280.0,5280.0,4960.0);
 vec4 tile=vec4(3040.0,720.0,4040.0,1720.0);
 vec4 crop=vec4(3040.0,880.0,3296.0,1136.0);
 float geographic=border_weight(p,whole,180.0);
 float tile_w=border_weight(p,tile,40.0);
 float crop_w=border_weight(p,crop,12.0);
 vec3 photo=texture(whole_photo,photo_uv(p,whole)).rgb;
 photo=mix(photo,texture(tile_photo,photo_uv(p,tile)).rgb,tile_w);
 photo=mix(photo,texture(crop_photo,photo_uv(p,crop)).rgb,crop_w);
 // Aerial imagery includes real baked sunlight and canopy. Do not treat
 // it as intrinsic near albedo. Its hue is softly retained and its actual
 // colour becomes dominant only as scan microdetail fades with distance.
 float lum=luma(photo);
 float green=photo.g-max(photo.r,photo.b);
 float meadow=smoothstep(.006,.043,green)*smoothstep(.055,.13,lum);
 float canopy=(1.0-smoothstep(.024,.10,lum))*(1.0-smoothstep(.015,.038,green));
 // Physical terrain is unchanged by image-derived visual cover.
 float high=world_p.y+1000.0;
 float cliff=(1.0-smoothstep(.48,.80,n.y));
 float snowline=smoothstep(2220.0,2740.0,high)*(1.0-smoothstep(.56,.88,cliff));
 float photographed_snow=smoothstep(.34,.66,min(photo.r,min(photo.g,photo.b)))*(1.0-meadow);
 float snow=mix(snowline,max(snowline*.55,photographed_snow*smoothstep(2050.0,2350.0,high)),geographic);
 float rock=max(cliff,smoothstep(1970.0,2420.0,high))*(1.0-snow);
 float soil=mix(.22,(1.0-smoothstep(.04,.11,green))*(1.0-meadow)+canopy*.27,tile_w)*(1.0-snow)*(1.0-rock);
 soil=clamp(soil,0.0,1.0);
 float grass=max(0.0,1.0-snow-rock-soil);
 vec4 w=vec4(grass,soil,rock,snow);w/=max(.001,dot(w,vec4(1.0)));
 vec3 tri=pow(abs(n),vec3(3.0));tri/=max(.001,dot(tri,vec3(1.0)));
 vec3 ga=texture(grass_color,p/grass_span_m).rgb;
 vec3 sa=texture(soil_color,p/soil_span_m).rgb;
 vec3 ra=triplanar_rgb(rock_color,world_p,tri,rock_span_m);
 vec3 sn=texture(snow_color,p/3.0).rgb;
 vec3 surface=ga*w.x+sa*w.y+ra*w.z+sn*w.w;
 vec3 hue=clamp(photo/max(lum,.045),vec3(.60),vec3(1.55));
 surface*=mix(vec3(1.0),hue,.50*geographic*(1.0-w.w));
 // Preserve real photo landcover, paths, rock formations and forest patches
 // at medium/far scale. No synthetic texture tiling in the distant hills.
 float far_photo=geographic*mix(.68,.90,tile_w)*smoothstep(22.0,135.0,dist);
 ALBEDO=mix(surface,photo*1.12,far_photo);
 float rough=texture(grass_roughness,p/grass_span_m).r*w.x+(soil_roughness_is_arm?texture(soil_roughness,p/soil_span_m).g:texture(soil_roughness,p/soil_span_m).r)*w.y+(rock_roughness_is_arm?triplanar_rgb(rock_roughness,world_p,tri,rock_span_m).g:triplanar_r(rock_roughness,world_p,tri,rock_span_m))*w.z+texture(snow_roughness,p/3.0).r*w.w;
 ROUGHNESS=mix(clamp(rough,.54,.99),.88,smoothstep(50.0,180.0,dist));
 SPECULAR=.24;
 vec2 gn=texture(grass_normal,p/grass_span_m).rg*2.0-1.0;
 vec2 so=texture(soil_normal,p/soil_span_m).rg*2.0-1.0;
 vec2 rn=texture(rock_normal,p/rock_span_m).rg*2.0-1.0;
 vec2 sr=texture(snow_normal,p/3.0).rg*2.0-1.0;
 vec2 detail=gn*w.x+so*w.y+rn*w.z+sr*w.w;
 vec3 pert=vec3(detail.x,0.0,detail.y);pert-=n*dot(pert,n);
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+pert*.65*(1.0-smoothstep(12.0,95.0,dist))),0.0)).xyz);
}
