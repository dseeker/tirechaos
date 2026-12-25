shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// WebGL2 material: eleven samplers, well below a 16-unit fragment budget.
// Same height mesh, physical surface map and scanned PBR materials. Texture
// cost is deliberately lower than desktop's triplanar/29-map material.
uniform sampler2D cover_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cover_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cover_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D path_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ice_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform int biome=0;
uniform int stage_index=0;
uniform float wind_clock=0.0;
uniform bool distant_backdrop=false;
uniform float snow_line=104.0;
uniform vec4 tarn_sites[4];
uniform vec4 tarn_levels;
varying vec3 world_p;
varying vec3 world_n;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){
 vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
// Localized 3x3 cellular crust; only evaluates within the lava channel.
float crust_edge(vec2 p){
 vec2 cell=floor(p),f=fract(p); float a=100.0,b=100.0;
 for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
  vec2 o=vec2(float(x),float(y)); vec2 q=o+vec2(hash(cell+o),hash(cell+o+vec2(23.1,7.9)))-f;
  float d=dot(q,q); if(d<a){b=a;a=d;}else if(d<b){b=d;}
 }
 return 1.0-smoothstep(.02,.17,sqrt(b)-sqrt(a));
}
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec2 p=world_p.xz; vec3 n=normalize(world_n);
 float macro=noise(p*.045)*.68+noise(p*.13)*.32;
 float patch=noise(p*.31);
 float slope=1.0-abs(n.y);
 float rock=smoothstep(.13,.41,slope+.15*(patch-.5));
 if(stage_index==2){rock=max(rock,.68*smoothstep(.43,.88,macro+slope));}
 if(stage_index>=4){rock=max(rock,smoothstep(.18,.58,slope+.14*(patch-.5)));}
 float exposed=.5+.21*sin(p.x*.19+p.y*.28)+.15*sin(p.x*.43-p.y*.17)+.14*cos(p.x*.08+p.y*.14);
 float dirt=smoothstep(.55,.89,exposed+.12*(patch-.5))*(1.0-rock)*.55;
 if(stage_index==0){dirt*=.52;}
 if(biome!=0){dirt*=.50;}
 float tile=(biome==0?1.7:2.4)*(distant_backdrop?2.8:1.0);
 vec2 uv=p/tile; vec2 uv2=vec2(uv.x*.81-uv.y*.57,uv.x*.57+uv.y*.81)*.64+vec2(.31,.77);
 vec3 a=mix(texture(cover_albedo,uv).rgb,texture(cover_albedo,uv2).rgb,.36);
 vec3 an=texture(cover_normal,uv).rgb;
 float ar=texture(cover_rough,uv).r;
 vec2 ruv=p/2.5;
 if(slope>.34){ruv=world_p.xy/2.5;}
 vec3 b=texture(rock_albedo,ruv).rgb;
 vec3 bn=texture(rock_normal,ruv).rgb;
 float br=texture(rock_rough,ruv).r;
 vec3 c=texture(path_albedo,p/1.6).rgb;
 vec3 cn=texture(path_normal,p/1.6).rgb;
 float cr=texture(path_rough,p/1.6).r;
 vec3 col=mix(mix(a,b,rock),c,dirt);
 vec3 nm=mix(mix(an,bn,rock),cn,dirt);
 float rough=mix(mix(ar,br,rock),cr,dirt);
 if(stage_index<=1){col*=mix(vec3(.94,1.10,.79),vec3(1),max(rock,dirt));}
 if(stage_index==2){
  float meadow=smoothstep(.40,.76,patch)*(1.0-rock)*smoothstep(8.0,56.0,p.x)*.54;
  col=mix(col,texture(grass_albedo,p/1.9).rgb,meadow);
 }
 if(stage_index>=4){
  float ribbon=1.0-smoothstep(1.0,2.38,abs(p.y-.65*sin(p.x*.13))+.14*(patch-.5));
  float meadow=0.0;float wet=0.0;
  if(stage_index==4){
   meadow=smoothstep(snow_line-6.0,snow_line+9.0,p.x)*(1.0-rock);
   for(int i=0;i<4;i++){
    vec4 site=tarn_sites[i];vec2 rel=(p-site.xy)/site.zw;
    float ang=atan(rel.y,rel.x);
    float d=length(rel)/(1.0+.07*sin(ang*3.0+tarn_levels[i]*.041)+.04*cos(ang*5.0-.8));
    wet=max(wet,(1.0-smoothstep(.91,1.22,d))*(1.0-smoothstep(.08,.80,world_p.y-tarn_levels[i])));
   }
  }
  ribbon*=1.0-max(meadow,wet);
  if(distant_backdrop){ribbon=0.0;}
  vec3 ice=texture(ice_albedo,p/2.45).rgb;
  float il=dot(ice,vec3(.2126,.7152,.0722));
  ice=mix(ice,il*vec3(.72,.94,1.16),.6);
  col=mix(col,ice,ribbon*.75);
  col=mix(col,texture(grass_albedo,p/1.75).rgb,meadow*(1.0-wet));
  col=mix(col,b*vec3(.64,.73,.77),wet);
  rough=mix(rough,.26,ribbon*.75);
  if(stage_index==4){
   float powder=(1.0-rock)*(1.0-max(meadow,wet))*(1.0-ribbon);
   float windfield=noise(p*vec2(.011,.026)+vec2(17.4,8.1));
   float crust=smoothstep(.33,.79,noise(p*vec2(.062,.21)+vec2(windfield*3.0,2.4))*.64+windfield*.36);
   col*=mix(vec3(1.0),mix(vec3(.79,.88,.99),vec3(1.05,1.04,1.01),crust),powder);
   vec2 grains=p*vec2(5.5,8.0)+vec2(crust*2.3,windfield*1.6);
   float micro=noise(grains);
   vec2 grain_grad=vec2(noise(grains+vec2(.31,0.0))-micro,noise(grains+vec2(0.0,.31))-micro);
   nm.xy+=grain_grad*.09*powder*(distant_backdrop?0.0:1.0)*(1.0-smoothstep(10.0,40.0,length(VERTEX)));
   rough=mix(rough,mix(.68,.96,crust),powder*.68);
  }
 }
 if(stage_index==3&&!distant_backdrop){
  float lava=(1.0-smoothstep(1.13,1.68,abs(p.y-8.0-2.0*sin(p.x*.14))));
  if(lava>.005){
   vec2 advected=vec2(p.x-wind_clock*.56,p.y);
   vec2 crust_uv=(advected+vec2(noise(advected*.58),noise(advected*.71+vec2(22.0,8.0)))*.57)*vec2(1.37,1.92);
   float veins=crust_edge(crust_uv);
   vec2 bc=floor(advected*vec2(.78,1.12)),bf=fract(advected*vec2(.78,1.12))-.5;
   float age=fract(wind_clock*.41+hash(bc));
   float bubble=(1.0-smoothstep(.035,.12,abs(length(bf)-mix(.045,.31,age))))*sin(age*3.14159);
   veins=clamp(veins+bubble*.58,0.0,1.0);
   float fine=noise(advected*5.7);
   vec3 crust=mix(vec3(.023,.016,.013),vec3(.105,.041,.016),fine);
   col=mix(col,mix(crust,vec3(.62,.10,.009),veins),lava);
   EMISSION=vec3(1.7,.35,.025)*lava*(.07+.93*veins)*(.71+.29*fine);
   rough=mix(rough,.29+.57*(1.0-veins),lava);
  }
 }
 // Compatibility has no photometric exposure shoulder; retain alpine
 // snow/highlight detail rather than clipping the sun-facing white facets.
 if(stage_index==4){col*=.74;}
 ALBEDO=col*mix(.87,1.11,macro);
 NORMAL_MAP=nm; NORMAL_MAP_DEPTH=distant_backdrop?.32:.83;
 ROUGHNESS=clamp(rough,.28,1.0); SPECULAR=.34;
}
