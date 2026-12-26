uniform sampler2D habitat_weights:filter_linear_mipmap,repeat_disable;
uniform sampler2D plant_likelihood:filter_linear_mipmap,repeat_disable;
uniform sampler2D geom_exposure:filter_linear_mipmap,repeat_disable;
uniform sampler2D survey_light_normals:filter_linear_mipmap,repeat_disable;
uniform sampler2D grass_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D heath_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sparse_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wet_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D mossy_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D dark_rock_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D scree_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec2 source_min;
uniform vec2 source_span=vec2(2980.);
uniform vec2 source_size=vec2(597.);
uniform bool distant_backdrop=false;
uniform bool summer_moor=false;
varying vec3 world_p;
varying vec3 world_n;
vec2 survey_uv(vec2 p){return (clamp((p-source_min)/source_span,0.,1.)*(source_size-1.)+.5)/source_size;}
float survey_hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float survey_noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(survey_hash(i),survey_hash(i+vec2(1,0)),f.x),mix(survey_hash(i+vec2(0,1)),survey_hash(i+vec2(1,1)),f.x),f.y);}
mat2 survey_rotation(float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));}
vec2 survey_domain(vec2 p){return p+2.1*vec2(survey_noise(p*.048),survey_noise(p*.048+53.));}
vec2 survey_tile(vec2 p,float m,float a){return survey_rotation(a)*p/m;}
vec3 survey_sample(sampler2D t,vec2 u,float foot){return textureGrad(t,u,dFdx(u)*foot,dFdy(u)*foot).rgb;}
vec3 survey_blend(sampler2D t,vec2 p,float m,float a,float foot){vec2 u=survey_tile(p,m,a);vec2 v=survey_tile(p+vec2(7.7,-13.1),m,a+.68);return mix(survey_sample(t,u,foot),survey_sample(t,v,foot),smoothstep(.2,.8,survey_noise(p*.16)));}
vec3 survey_tri(sampler2D t,vec3 p,vec3 n,float m,float a,float foot){vec3 w=pow(abs(n),vec3(5));w/=max(dot(w,vec3(1)),.0001);return w.x*survey_blend(t,p.zy,m,a,foot)+w.y*survey_blend(t,p.xz,m,a,foot)+w.z*survey_blend(t,p.xy,m,a,foot);}
vec4 survey_weights(vec3 p){vec4 w=texture(habitat_weights,survey_uv(p.xz));return w/max(dot(w,vec4(1)),.001);}
vec3 survey_normal(vec3 p,vec3 n,float dist){vec3 q=normalize(texture(survey_light_normals,survey_uv(p.xz)).xyz*2.-1.);return normalize(mix(normalize(n),q,smoothstep(18.,125.,dist)));}
vec3 survey_color_signals(vec3 p,vec3 n,vec4 w,float dist,bool web,vec4 e,vec4 plant){
 vec2 q=survey_domain(p.xz);float foot=1.+5.*smoothstep(20.,155.,dist);
 vec3 g=survey_blend(grass_color,q,2.,.17,foot)*vec3(.88,.94,.83);
 vec3 h=mix(survey_blend(heath_color,q,2.,-.61,foot),survey_blend(sparse_color,q,2.,.52,foot),.54)*vec3(.83,.82,.79);
 vec3 wet=survey_blend(wet_color,q,1.3,-.31,foot)*vec3(.73,.73,.71);
 vec3 rock=survey_tri(mossy_color,p,n,3.,.27,foot);
 vec3 dark=survey_tri(dark_rock_color,p+vec3(7.1,0.,-13.),n,2.421,-.33,foot);
 vec3 scree=survey_tri(scree_color,p,n,1.5,.51,foot);
 rock=mix(rock,dark,clamp(.12+.37*e.r+.13*e.b,0.,.65));
 rock=mix(rock,scree,e.g*(1.-e.r)*.72)*vec3(.85,.89,.83);
 if(summer_moor){
  // Glen Coe midsummer: olive sedge/acid grass, straw-heather and distinctly
  // dark wet crags. Preserve photographic luminance variation, not solid
  // color fills. Drainage/exposure and habitat source control the contrast.
  float green_hollow=clamp(plant.a*.68+(1.-e.r)*plant.g*.32,0.,1.);
  g*=mix(vec3(.79,1.13,.77),vec3(.61,1.26,.91),green_hollow);
  h*=mix(vec3(.91,.95,.97),vec3(.76,1.13,.82),green_hollow);
  wet*=vec3(.80,.86,.96);
  rock*=mix(vec3(.94,1.02,1.05),vec3(.74,.82,.92),e.r);
  // Source exposure controls dark cliff faces; broad exposed ribs stay
  // mineral rather than acquiring a green blanket. No elevation displacement.
  rock=mix(rock,dark*vec3(.96,1.04,1.18),e.r*.35);
 }
 vec3 color=w.x*g+w.y*h+w.z*wet+w.w*rock;
 float macro=survey_noise(p.xz*.011)*.65+survey_noise(p.xz*.039)*.35;
 color*=mix(.88,1.08,macro)*mix(1.,.90,plant.a);
 color=mix(color,vec3(dot(color,vec3(.2126,.7152,.0722))),summer_moor?.04:.12);
 return max(color*(web?.90:1.),vec3(.01));
}

vec3 survey_color(vec3 p,vec3 n,vec4 w,float dist,bool web){
 vec2 uv=survey_uv(p.xz);return survey_color_signals(p,n,w,dist,web,texture(geom_exposure,uv),texture(plant_likelihood,uv));
}
