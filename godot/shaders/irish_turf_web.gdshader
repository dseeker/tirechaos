shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Eight photo-PBR samplers keep WebGL well within its fragment texture-unit
// budget. Native uses the full per-surface normal/ORM model.
uniform sampler2D leaf_color:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D leaf_normal:hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D leaf_orm:repeat_enable,filter_linear_mipmap;
uniform sampler2D sparse_color:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D gravel_color:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D short_color:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D short_normal:hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D short_rough:repeat_enable,filter_linear_mipmap;
uniform float wind_clock=0.0;
varying vec3 world_p;
varying vec3 world_n;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){
 vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex(){
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec2 p=world_p.xz;
 float field=noise(p*.035)*.72+noise(p*.089)*.28;
 float tuft=noise(p*.42+vec2(7.5,2.1))*.58+noise(p*1.1)*.42;
 float slope=1.0-abs(normalize(world_n).y);
 float exposed=.5+.21*sin(p.x*.19+p.y*.28)+.15*sin(p.x*.43-p.y*.17)+.14*cos(p.x*.08+p.y*.14);
 float dirt=max(smoothstep(.72,.93,exposed+.12*(tuft-.5))*.46,.75*smoothstep(.16,.42,slope));
 float groom=clamp(.24+.54*smoothstep(.20,.80,field)+.11*(tuft-.5),.18,.79);
 float bare=(1.0-dirt)*smoothstep(.62,.87,tuft*.65+(1.0-field)*.35)*.48;
 vec2 leaf_uv=p/2.0;
 vec2 uv2=vec2(leaf_uv.x*.819152-leaf_uv.y*.573576,leaf_uv.x*.573576+leaf_uv.y*.819152)+vec2(.31,.67);
 float blend=smoothstep(.19,.81,noise(p*.48+vec2(11.0,4.0)));
 vec3 leaf=mix(texture(leaf_color,leaf_uv).rgb,texture(leaf_color,uv2).rgb,blend);
 vec3 short_turf=texture(short_color,p).rgb;
 float lum=dot(short_turf,vec3(.2126,.7152,.0722));
 short_turf=mix(short_turf,vec3(lum),.23)*.86;
 vec3 col=mix(leaf,short_turf,groom);
 col=mix(col,texture(sparse_color,p/2.0+vec2(.28,.11)).rgb,bare);
 col=mix(col,texture(gravel_color,p).rgb,dirt);
 vec3 normal_map=mix(texture(leaf_normal,leaf_uv).rgb,texture(short_normal,p).rgb,groom);
 normal_map=mix(normal_map,vec3(.5,.5,1.0),clamp(dirt+bare*.5,0.0,1.0));
 vec2 orm=texture(leaf_orm,leaf_uv).rg;
 ALBEDO=col*mix(.94,1.05,field);
 NORMAL_MAP=normal_map;
 NORMAL_MAP_DEPTH=.75;
 AO=mix(1.0,orm.r,.48);
 ROUGHNESS=clamp(mix(mix(orm.g,texture(short_rough,p).r,groom),.86,dirt),.72,.99);
 SPECULAR=.29;
}
