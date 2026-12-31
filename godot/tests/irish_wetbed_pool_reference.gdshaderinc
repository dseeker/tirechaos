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
// Bound from the actual latched IrishRegionalTerrain physical profile.
uniform bool wetbed_natural_banks=false;
uniform bool wetbed_pool_riffle=false;
uniform sampler2D wetbed_color:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wetbed_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D wetbed_orm:repeat_enable,filter_linear_mipmap_anisotropic;
float pond_bed(vec3 p,vec4 q,float level){
 vec2 offset=p.xz-q.xy;
 if(any(greaterThan(abs(offset),q.zw*(wetbed_natural_banks?1.36:1.2))))return 0.0;
 vec2 rel=offset/q.zw;
 float angle=length(rel)>.00001?atan(rel.y,rel.x):0.0;
 float outline=1.0+.07*sin(angle*3.0+level*.041)+.04*cos(angle*5.0-.8);
 if(wetbed_natural_banks){
  float phase=level*.041+q.x*.013;
  outline=1.0+.18*exp(8.0*(cos(angle-phase)-1.0))-.16*exp(10.0*(cos(angle-phase-1.6)-1.0))+.11*exp(6.0*(cos(angle-phase-3.05)-1.0))+.025*sin(angle*5.0+.4);
 }
 float shore=length(rel)/outline;
 float depth=level-p.y;
 // Original physical site uses shore<1.02 and collision height<level-.025.
 // The physical natural bank query compares height to the already
 // formed level-minus-.025 threshold, not a second subtract. Keep the
 // same ordered float predicate; a GPU rounded depth otherwise leaked
 // the actual dry sample (270.75,99.74147034,-73.5).
 if(shore>=1.02 || (wetbed_natural_banks?!(p.y<level-.025):depth<=.025))return 0.0;
 return smoothstep(.025,.065,depth);
}
float wetbed_river_level(float x){
 float t=clamp((x+12.0)/912.0,0.0,1.0);
 return 9.0+135.0*(1.0-.82*t-.18*smoothstep(.03,.94,t))-2.3;
}
float wetbed_gaussian(float x,float mu,float spread){
 float q=(x-mu)/spread;
 return exp(-q*q);
}
float wetbed_river_width(float x,float side){
 float base=3.8+.65*sin(x*.022)+.35*cos(x*.039);
 if(!wetbed_natural_banks)return base;
 if(wetbed_pool_riffle){
  // Exact source centerline curvature, longitudinal fall, and authored
  // asymmetric natural reach envelopes (IrishRollingMeadows.river_width).
  float tangent=22.0*.011*cos(x*.011+.7)+15.0*.024*cos(x*.024+.5);
  float second=-22.0*.011*.011*sin(x*.011+.7)-15.0*.024*.024*sin(x*.024+.5);
  float curvature=second/pow(1.0+tangent*tangent,1.5);
  float bend=smoothstep(.001,.009,abs(curvature));
  float fall=(wetbed_river_level(x-3.0)-wetbed_river_level(x+3.0))/6.0;
  float fast=smoothstep(.125,.165,fall);
  float reach_width=3.05+1.65*bend-.45*fast+.22*(1.0-fast);
  float pools=wetbed_gaussian(x,213.0,46.0)+1.25*wetbed_gaussian(x,516.0,73.0)+.85*wetbed_gaussian(x,704.0,37.0);
  float riffles=.40*wetbed_gaussian(x,350.0,31.0)+.55*wetbed_gaussian(x,620.0,37.0);
  float outer=-side*1.05*clamp(curvature/.009,-1.0,1.0);
  float pocket=side*.45*(wetbed_gaussian(x,190.0,45.0)-wetbed_gaussian(x,492.0,62.0)+wetbed_gaussian(x,730.0,43.0));
  return clamp(reach_width+pools-riffles+outer+pocket,2.25,6.6);
 }
 float pools=.64*sin(x*.015+1.2)+.36*cos(x*.027-.7);
 float flank=side*(.56*sin(x*.019+.5)+.22*cos(x*.039+1.2));
 return clamp(base+pools+flank,2.4,6.1);
}
float brook_bed(vec3 p){
 float x=p.x;
 if(x<=99.0 || x>=808.0)return 0.0;
 float center=67.0+22.0*sin(x*.011+.7)+15.0*sin(x*.024+.5);
 float width=wetbed_river_width(x,sign(p.z-center))*smoothstep(99.0,116.0,x)*(1.0-smoothstep(792.0,808.0,x));
 if(width<.25)return 0.0;
 // Actual physical query is double precision while world vertex/GLSL
 // centers are float32. At the exact outside boundary, source center
 // roundoff of 4–8 micrometres admitted two physical dry pixels. Keep
 // a 50µm conservative visual margin only for natural banks; no scoring,
 // collisions or actual water shape changes. Strict real sampled wet
 // coverage must still be total, and the original legacy predicate exact.
 float offset=abs(p.z-center);
 if(wetbed_natural_banks?offset>=width-.00005:offset/width>=1.0)return 0.0;
 float level=wetbed_river_level(x);
 float depth=level-p.y;
 if(wetbed_natural_banks && !(p.y<level-.025))return 0.0;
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