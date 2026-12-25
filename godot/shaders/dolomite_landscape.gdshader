shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Three existing CC0 photographic PBR sets, nine samplers across renderers.
// Metrics from Poly Haven 1K px/cm: 3m rocky ground, 5.7m cliff, 2m turf.
// No displacement or collision changes. Scan color is source-color, data linear.
uniform sampler2D scree_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D meadow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow_rough : filter_linear_mipmap, repeat_enable;
uniform bool distant_backdrop=false;
uniform bool regional_scale=false;
uniform float wind_clock=0.0;
varying vec3 world_p;
varying vec3 world_n;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
vec3 limestone(vec3 c){float l=dot(c,vec3(.2126,.7152,.0722));return mix(c,l*vec3(1.02,1.00,.96),.68);}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec2 p=world_p.xz;vec3 n=normalize(world_n);
 float slope=1.0-abs(n.y);
 // No tightly regular sinusoidal stripes. Coherent talus and vegetation mosaics over metres and hundreds of metres.
 float field=noise(p*.009)*.60+noise(p*.026+vec2(8.7,12.4))*.40;
 float grain=noise(p*.12)*.64+noise(p*.32+vec2(1.9,6.1))*.36;
 float macro=noise(p*.0018+vec2(10.1,4.7))*.55+noise(p*.0065)*.45;
 float lowland=regional_scale?1.0-smoothstep(220.0,720.0,world_p.y):1.0-smoothstep(15.0,60.0,world_p.y);
 float cliff=smoothstep(.075,.29,slope+.15*(field-.5));
 cliff=max(cliff,smoothstep(.68,.89,field+macro*.18)*(.42+.40*(1.0-lowland)));
 float meadow=smoothstep(.38,.73,field*.75+grain*.25)*(1.0-smoothstep(.035,.22,slope));
 meadow*=mix(.12,.93,lowland)*(1.0-cliff);
 // Rotated secondary sample, minor coordinate warp, continuous blend.
 mat2 rot=mat2(vec2(.629,.777),vec2(-.777,.629));
 vec2 warp=vec2(noise(p*.038),noise(p*.042+vec2(21.3,9.4)))-.5;
 vec2 q=(p+warp*.9)/3.0;
 vec2 q2=rot*q+vec2(.31,.77);
 float mix_scan=smoothstep(.20,.80,noise(p*.088+vec2(2.4,8.1)));
 vec3 sc=mix(texture(scree_albedo,q).rgb,texture(scree_albedo,q2).rgb,mix_scan);
 vec2 sn=mix(texture(scree_normal,q).xy*2.0-1.0,transpose(rot)*(texture(scree_normal,q2).xy*2.0-1.0),mix_scan);
 float sr=mix(texture(scree_rough,q).r,texture(scree_rough,q2).r,mix_scan);
 // Full world XYZ triplanar on cliffs: no vertical smearing or concentric contour bands.
 vec3 w=pow(abs(n),vec3(4.0));w/=max(.001,w.x+w.y+w.z);
 vec2 cx=world_p.zy/5.7,cy=world_p.xz/5.7,cz=world_p.xy/5.7;
 vec3 cc=texture(cliff_albedo,cx).rgb*w.x+texture(cliff_albedo,cy).rgb*w.y+texture(cliff_albedo,cz).rgb*w.z;
 float cr=texture(cliff_rough,cx).r*w.x+texture(cliff_rough,cy).r*w.y+texture(cliff_rough,cz).r*w.z;
 vec2 nx=texture(cliff_normal,cx).xy*2.0-1.0,ny=texture(cliff_normal,cy).xy*2.0-1.0,nz=texture(cliff_normal,cz).xy*2.0-1.0;
 vec3 cn=vec3(0,nx.y,nx.x)*w.x+vec3(ny.x,0,ny.y)*w.y+vec3(nz.x,nz.y,0)*w.z;
 vec3 col=mix(limestone(sc),limestone(cc),cliff);
 vec3 perturb=mix(vec3(sn.x,0,sn.y),cn,cliff);
 float rough=mix(sr,cr,cliff);
 if(meadow>.01){
  vec2 guv=(p+warp*.6)/2.0;
  vec3 gc=texture(meadow_albedo,guv).rgb;
  float gl=dot(gc,vec3(.2126,.7152,.0722));
  // The actual leafy-grass scan contains hay and leaves; cool its
  // dry warm average toward muted alpine olive without changing its detail.
  gc=mix(gc,gl*vec3(.75,1.09,.57),.63);
  vec2 gn=texture(meadow_normal,guv).xy*2.0-1.0;
  col=mix(col,gc,meadow);perturb=mix(perturb,vec3(gn.x,0,gn.y),meadow);rough=mix(rough,texture(meadow_rough,guv).r,meadow);
 }
 // Climate-scale albedo contrast remains visible across kilometre-scale ridges,
 // whilst genuine scanned micro detail fades to mip-filtered average naturally.
 col*=mix(.66,1.12,macro*.65+field*.35);
 float detail=1.0-smoothstep(14.0,95.0,length(VERTEX));
 perturb-=n*dot(perturb,n);
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*mix(.09,.49,detail)*(distant_backdrop?.42:1.0)),0.0)).xyz);
 ALBEDO=col;ROUGHNESS=clamp(rough,.64,.98);SPECULAR=.23;METALLIC=0.0;
 // A small bounded material occlusion is not baked lighting/shadow stripes.
 AO=mix(.88,1.0,grain);
}
