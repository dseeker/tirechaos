// Ground-only source wetbed shading. The visual water-bearing tiles are
// exactly the physical 2m collision triangles (required independent LOD flag).
// This is therefore evaluated against actual triangle world_p.y, not a
// coastline tint, a coarse atlas or new geometry. All dry fragments are zero.
// Keep formulas aligned to IrishRollingMeadows and IrishRegionalTerrain.
// Source sediment: Poly Haven brown_mud_rocks_01, original CC0 1.3m PBR.
uniform vec4 wetbed_pond0=vec4(0.0,0.0,1.0,1.0);
uniform vec4 wetbed_pond1=vec4(0.0,0.0,1.0,1.0);
uniform vec4 wetbed_pond2=vec4(0.0,0.0,1.0,1.0);
uniform vec3 wetbed_levels=vec3(-999.0);
uniform sampler2D wetbed_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wetbed_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wetbed_orm:repeat_enable,filter_linear_mipmap_anisotropic;
float pond_bed(vec3 p,vec4 q,float level){
 vec2 offset=p.xz-q.xy;
 if(any(greaterThan(abs(offset),q.zw*1.2)))return 0.0;
 vec2 rel=offset/q.zw;
 float angle=length(rel)>.00001?atan(rel.y,rel.x):0.0;
 float shore=length(rel)/(1.0+.07*sin(angle*3.0+level*.041)+.04*cos(angle*5.0-.8));
 float depth=level-p.y;
 // Original physical site uses shore<1.02 and collision height<level-.025.
 if(shore>=1.02 || depth<=.025)return 0.0;
 return smoothstep(.025,.065,depth);
}
float brook_bed(vec3 p){
 float x=p.x;
 if(x<=99.0 || x>=808.0)return 0.0;
 float center=67.0+22.0*sin(x*.011+.7)+15.0*sin(x*.024+.5);
 float width=(3.8+.65*sin(x*.022)+.35*cos(x*.039))*smoothstep(99.0,116.0,x)*(1.0-smoothstep(792.0,808.0,x));
 if(width<.25 || abs(p.z-center)/width>=1.0)return 0.0;
 float t=clamp((x+12.0)/912.0,0.0,1.0);
 float level=9.0+135.0*(1.0-.82*t-.18*smoothstep(.03,.94,t))-2.3;
 float depth=level-p.y;
 return depth>.025?smoothstep(.025,.065,depth):0.0;
}
float wetbed_weight(vec3 p){
 if(distant_backdrop)return 0.0;
 return max(max(pond_bed(p,wetbed_pond0,wetbed_levels.x),pond_bed(p,wetbed_pond1,wetbed_levels.y)),max(pond_bed(p,wetbed_pond2,wetbed_levels.z),brook_bed(p)));
}
vec2 wetbed_uv(vec3 p){return terrain_uv(p.xz,1.3,.37);}
vec3 wetbed_norm(vec3 tex){
 vec2 xy=transpose(cover_rotation(.37))*(tex.xy*2.0-1.0);
 xy*=min(1.0,.999/max(length(xy),.001));
 return vec3(xy,sqrt(max(.001,1.0-dot(xy,xy))));
}