shader_type spatial;
render_mode diffuse_lambert,specular_disabled;
// Native retains its full terrain shader. Web uses the actual short-turf
// scan as its dominant green surface rather than yellow leafy-grass color.
// Mipmapping and moderate anisotropy limit grazing-angle shimmer; no strong
// repeated high-frequency normal/ORM perturbation or procedural hash noise.
uniform sampler2D leaf_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sparse_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D short_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D short_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform float wind_clock=0.0;
uniform bool distant_backdrop=false;
varying vec3 world_p;
varying vec3 world_n;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec2 p=world_p.xz;
 float field=.5+.24*sin(p.x*.033+p.y*.052)+.18*cos(p.x*.078-p.y*.036);
 float patch=.5+.23*sin(p.x*.27+p.y*.23)+.20*cos(p.x*.61-p.y*.18);
 float slope=1.0-abs(normalize(world_n).y);
 float exposed=.5+.21*sin(p.x*.19+p.y*.28)+.15*sin(p.x*.43-p.y*.17)+.14*cos(p.x*.08+p.y*.14);
 float dirt=max(smoothstep(.72,.93,exposed+.12*(patch-.5))*.46,.75*smoothstep(.16,.42,slope));
 vec2 uv=p/2.6;
 vec2 uv2=vec2(uv.x*.819152-uv.y*.573576,uv.x*.573576+uv.y*.819152)*.72+vec2(.31,.67);
 float far_detail=smoothstep(12.0,38.0,length(VERTEX));
 vec3 turf=mix(texture(short_color,uv).rgb,texture(short_color,uv2).rgb,clamp(field,.16,.84));
 // The scanned near-field retains fine grain; distant turf gets an explicit
 // coarse mip and broad color variation, never visible repeated leaf rows.
 turf=mix(turf,textureLod(short_color,uv*.29,5.0).rgb,far_detail*.88);
 vec3 leaf=texture(leaf_color,p/4.7).rgb;
 vec3 col=mix(turf,leaf,smoothstep(.35,.8,patch)*.15);
 col=mix(col,texture(sparse_color,p/4.1).rgb,smoothstep(.7,.93,patch)*.14);
 col=mix(col*vec3(.86,1.0,.82),texture(gravel_color,p/3.2).rgb,dirt);
 float lum=dot(col,vec3(.2126,.7152,.0722));
 ALBEDO=mix(col,vec3(lum),.35)*vec3(.91,.78,1.02)*mix(.65,.82,field);
 NORMAL_MAP=mix(texture(short_normal,uv).rgb,vec3(.5,.5,1.0),dirt);
 NORMAL_MAP_DEPTH=distant_backdrop?.02:mix(.16,.01,far_detail);
 ROUGHNESS=.89;
 AO=mix(.85,1.0,field);
}
