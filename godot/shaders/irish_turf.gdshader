shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// PBR source texel colors. Official scan dimensions: leafy / sparse 2m,
// gravel 1m. The earlier neon tint and perlin-painted bands are removed.
uniform sampler2D leaf_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_orm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sparse_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sparse_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sparse_orm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_orm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D short_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D short_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D short_rough:repeat_enable,filter_linear_mipmap_anisotropic;
uniform bool distant_backdrop=false;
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
 vec3 n=normalize(world_n);
 // Irregular contiguous vegetation communities, not stripes aligned to roll.
 float field=noise(p*.035)*.72+noise(p*.089)*.28;
 float tuft=noise(p*.42+vec2(7.5,2.1))*.58+noise(p*1.1)*.42;
 float slope=1.0-abs(n.y);
 float exposed=.5+.21*sin(p.x*.19+p.y*.28)+.15*sin(p.x*.43-p.y*.17)+.14*cos(p.x*.08+p.y*.14);
 float dirt=smoothstep(.72,.93,exposed+.12*(tuft-.5))*.46;
 dirt=max(dirt,.75*smoothstep(.16,.42,slope));
 // Moderate grazed turf surrounded by actual photographed mixed grass.
 float groom=clamp(.24+.54*smoothstep(.20,.80,field)+.11*(tuft-.5),.18,.79);
 float bare=(1.0-dirt)*smoothstep(.62,.87,tuft*.65+(1.0-field)*.35)*.48;
 vec2 leaf_uv=p/2.0;
 mat2 rot=mat2(vec2(.819152,.573576),vec2(-.573576,.819152));
 vec2 uv2=rot*leaf_uv+vec2(.31,.67);
 float blend=smoothstep(.19,.81,noise(p*.48+vec2(11.0,4.0)));
 vec3 leaf=mix(texture(leaf_color,leaf_uv).rgb,texture(leaf_color,uv2).rgb,blend);
 // Distant hills retain plausible land-cover variation without repeating
 // oversized blades. Fog and aerial perspective remain the world lighting.
 if(distant_backdrop){
  vec3 turf=texture(short_color,p*.52).rgb;
  vec3 sparse=texture(sparse_color,p*.5).rgb;
  vec3 col=mix(mix(leaf,turf,groom),sparse,bare);
  col=mix(col,texture(gravel_color,p).rgb,dirt);
  ALBEDO=col*mix(.94,1.06,field);
  ROUGHNESS=.89;
  SPECULAR=.27;
 }else{
  vec3 ln1=texture(leaf_normal,leaf_uv).rgb*2.0-1.0;
  vec3 ln2=texture(leaf_normal,uv2).rgb*2.0-1.0;
  ln2.xy=transpose(rot)*ln2.xy;
  vec3 norm=normalize(mix(ln1,ln2,blend));
  vec2 orm=mix(texture(leaf_orm,leaf_uv).rg,texture(leaf_orm,uv2).rg,blend);
  vec2 su=p/1.0;
  vec3 short_turf=texture(short_color,su).rgb;
  // A procedural bright green carpet should not swamp all photographic brown.
  float lum=dot(short_turf,vec3(.2126,.7152,.0722));
  short_turf=mix(short_turf,vec3(lum),.23)*.86;
  vec3 col=mix(leaf,short_turf,groom);
  norm=normalize(mix(norm,texture(short_normal,su).rgb*2.0-1.0,groom));
  orm=mix(orm,vec2(.98,texture(short_rough,su).r),groom);
  if(bare>.003){
   vec2 uv=p/2.0+vec2(.28,.11);
   col=mix(col,texture(sparse_color,uv).rgb,bare);
   norm=normalize(mix(norm,texture(sparse_normal,uv).rgb*2.0-1.0,bare));
   orm=mix(orm,texture(sparse_orm,uv).rg,bare);
  }
  if(dirt>.005){
   col=mix(col,texture(gravel_color,p).rgb,dirt);
   norm=normalize(mix(norm,texture(gravel_normal,p).rgb*2.0-1.0,dirt));
   orm=mix(orm,texture(gravel_orm,p).rg,dirt);
  }
  ALBEDO=col*mix(.94,1.05,field);
  NORMAL_MAP=norm*.5+.5;
  NORMAL_MAP_DEPTH=.93;
  AO=mix(1.0,orm.r,.63);
  ROUGHNESS=clamp(orm.g,.72,.99);
  SPECULAR=.29;
 }
}
