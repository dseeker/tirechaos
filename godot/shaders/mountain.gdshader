shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// All color maps are sRGB, normal and scalar maps remain linear data.
uniform sampler2D cover_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cover_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cover_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D damp_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D damp_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D damp_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D damp_ao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D short_grass_ao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ice_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ice_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ice_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D basalt_ao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_ao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tarn_sites[4]; // same physical site centers and radii as MountainWorld
uniform vec4 tarn_levels;

uniform int biome = 0;
uniform int stage_index=0;
uniform float wind_clock=0.0;
uniform bool distant_backdrop=false;
uniform float snow_line=104.0;
varying vec3 world_p;
varying vec3 world_n;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
    vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
// Cellular plate edge used only on the active lava channel. Distorted,
// slow moving crust plates avoid a flat painted red strip.
float molten_veins(vec2 p){
    vec2 cell=floor(p),f=fract(p);
    float a=100.0,b=100.0;
    for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
        vec2 o=vec2(float(x),float(y));
        vec2 q=o+vec2(hash(cell+o),hash(cell+o+vec2(23.1,7.9)))-f;
        float d=dot(q,q);
        if(d<a){b=a;a=d;}else if(d<b){b=d;}
    }
    float edge=sqrt(b)-sqrt(a);
    return 1.0-smoothstep(0.025,0.13,edge);
}
float tarn_shore(vec2 p,int i){
    vec4 site=tarn_sites[i];
    vec2 rel=(p-site.xy)/site.zw;
    float a=atan(rel.y,rel.x);
    return length(rel)/(1.0+0.07*sin(a*3.0+tarn_levels[i]*0.041)+0.04*cos(a*5.0-0.8));
}
uniform bool caldera_regional=false;
float caldera_signed_distance(vec2 p){
 float d=1000000.0;
 if(p.x>75.0&&p.x<1830.0){
  float feeder=140.0+85.0*sin(p.x*.0035+.65)+35.0*sin(p.x*.012);
  d=min(d,abs(p.y-feeder)-3.4);
 }
 d=min(d,max(abs(p.x-(335.0+.19*p.y+18.0*sin(p.y*.014)))-2.5,abs(p.y-35.0)-330.0));
 d=min(d,max(abs(p.x-(910.0-.24*p.y+18.0*sin(p.y*.014+1.3)))-2.1,abs(p.y+85.0)-390.0));
 d=min(d,max(abs(p.x-(1490.0+.15*p.y+18.0*sin(p.y*.014+2.6)))-2.8,abs(p.y-95.0)-355.0));
 d=min(d,(length((p-vec2(480.0,-230.0))/vec2(33.0,23.0))-1.0)*23.0);
 d=min(d,(length((p-vec2(820.0,180.0))/vec2(43.0,31.0))-1.0)*31.0);
 d=min(d,(length((p-vec2(1200.0,-70.0))/vec2(36.0,24.0))-1.0)*24.0);
 d=min(d,(length((p-vec2(1650.0,365.0))/vec2(48.0,29.0))-1.0)*29.0);
 return d;
}
uniform bool caldera_radial=false;
uniform bool kilauea_survey=false;
uniform bool kilauea_basalt=false;
uniform vec4 kilauea_authored_hazards[6];
uniform bool kilauea_basin_heat=false;
uniform sampler2D kilauea_basin_sdf : filter_nearest, repeat_disable;
uniform vec4 kilauea_basin_grid=vec4(0.0);
float kilauea_basin_distance(vec2 p){
    if(!kilauea_basin_heat){return 1000000.0;}
    vec2 uv=(p-kilauea_basin_grid.xy)/2.0;
    ivec2 size=ivec2(kilauea_basin_grid.zw);
    if(any(lessThan(uv,vec2(0.0)))||any(greaterThan(uv,vec2(size-ivec2(1))))){return 1000000.0;}
    ivec2 q=min(ivec2(floor(uv)),size-ivec2(2));
    vec2 f=uv-vec2(q);
    float a=texelFetch(kilauea_basin_sdf,q,0).r;
    float b=texelFetch(kilauea_basin_sdf,q+ivec2(1,0),0).r;
    float c=texelFetch(kilauea_basin_sdf,q+ivec2(0,1),0).r;
    float d=texelFetch(kilauea_basin_sdf,q+ivec2(1,1),0).r;
    return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}
float kilauea_lava_distance(vec2 p){
    float d=1000000.0;
    for(int i=0;i<6;i++){
        vec4 pool=kilauea_authored_hazards[i];
        vec2 q=(p-pool.xy)/max(pool.zw,vec2(.001));
        d=min(d,(length(q)-1.0)*min(pool.z,pool.w));
    }
    return min(d,kilauea_basin_distance(p));
}
float radial_delta(float a,float b){return atan(sin(a-b),cos(a-b));}
float radial_caldera_distance(vec2 p){
 vec2 v=p-vec2(50.0,0.0);float r=length(v),a=atan(v.y,v.x),d=1000000.0;
 float feeders[3]=float[3](.68,2.25,-1.62);float widths[3]=float[3](3.0,3.8,2.7);
 float fissures[3]=float[3](340.0,850.0,1370.0);float fw[3]=float[3](2.6,2.4,3.1);
 for(int i=0;i<3;i++){
  if(r>65.0&&r<1590.0){
   float angle=feeders[i]+.13*sin(r*.006+float(i)*1.7);
   float delta=radial_delta(a,angle);
   if(abs(delta)<1.57079633){d=min(d,abs(delta)*r-widths[i]);}
  }
  float ridge=fissures[i]+27.0*sin(a*3.0+float(i)*1.2)+12.0*sin(a*7.0+float(i)*.4);
  float arc=max(0.0,.08-cos(a*2.0+float(i)*1.6))*r;
  d=min(d,max(abs(r-ridge)-fw[i],arc-.04));
 }
 d=min(d,(length((p-vec2(50.0,0.0))/vec2(24.0,22.0))-1.0)*22.0);
 d=min(d,(length((p-vec2(-680.0,350.0))/vec2(33.0,43.0))-1.0)*33.0);
 d=min(d,(length((p-vec2(500.0,-700.0))/vec2(42.0,29.0))-1.0)*29.0);
 d=min(d,(length((p-vec2(920.0,520.0))/vec2(45.0,33.0))-1.0)*33.0);
 d=min(d,(length((p-vec2(-1190.0,-620.0))/vec2(38.0,27.0))-1.0)*27.0);
 return d;
}


// World-projected multiscale scan sampling for the radial volcanic terrain.
// Rotate the secondary samples to avoid lining up repeated strata on
// differently oriented walls. Near sampling remains the measured source
// width; the broad color-only field carries the distant geological mass.
vec2 caldera_rotated(vec2 xy){return mat2(vec2(.509,.861),vec2(-.861,.509))*xy+vec2(.31,.67);}
vec2 caldera_warp(vec2 xy){
 return xy+vec2(noise(xy*.17+vec2(4.5,19.1)),noise(xy*.21+vec2(39.2,9.7)))*.32;
}
vec3 caldera_cliff_color(vec3 pos,vec3 w,float dist){
 vec2 x=pos.zy/2.421,y=pos.xz/2.421,z=pos.xy/2.421;
 vec3 a=texture(rock_albedo,x).rgb*w.x+texture(rock_albedo,y).rgb*w.y+texture(rock_albedo,z).rgb*w.z;
 vec3 b=texture(rock_albedo,caldera_rotated(caldera_warp(x))).rgb*w.x+texture(rock_albedo,caldera_rotated(caldera_warp(y))).rgb*w.y+texture(rock_albedo,caldera_rotated(caldera_warp(z))).rgb*w.z;
 float blend=.25+.50*noise(pos.xz*.19+vec2(14.2,1.7));
 vec3 base=mix(a,b,blend);
 float far_mix=smoothstep(21.0,66.0,dist);
 if(far_mix>.01){
  vec3 broad=texture(rock_albedo,caldera_rotated(pos.zy/14.3)).rgb*w.x+texture(rock_albedo,caldera_rotated(pos.xz/14.3)).rgb*w.y+texture(rock_albedo,caldera_rotated(pos.xy/14.3)).rgb*w.z;
  base=mix(base,broad,far_mix*.78);
 }
 return base;
}
// Volcanic flow: darker insulating mobile crust, discontinuous hot cracks,
// locally open incandescent pools and rarer bubble crowns. World metres,
// anti-aliased fissures, radial downslope advection; actual hazard unchanged.
vec2 radial_molten(vec2 p,float clock){
 vec2 v=p-vec2(50.0,0.0);
 float r=length(v);
 vec2 outward=v/max(r,1.0);
 vec2 direction=mix(vec2(-outward.y,outward.x)*.46,outward,smoothstep(20.0,85.0,r));
 vec2 adv=p-direction*clock*.26;
 vec2 warp=vec2(noise(adv*.27),noise(adv*.33+vec2(31.7,8.4)));
 vec2 plates=(adv+warp*2.35)*vec2(.76,1.13);
 float edge=molten_veins(plates);
 float hot_field=noise(adv*.29+vec2(12.4,4.7))*.68+noise(adv*.81)*.32;
 float window=smoothstep(.33,.64,hot_field);
 float open=smoothstep(.69,.86,hot_field);
 float aa=clamp(length(fwidth(plates))*.32,0.0,.38);
 float vein=smoothstep(.66-aa,.94+aa,edge)*window;
 vec2 bc=floor(adv*.48),bf=fract(adv*.48)-.5;
 float age=fract(clock*.24+hash(bc));
 float ring=(1.0-smoothstep(.025,.073+aa,abs(length(bf)-mix(.045,.28,age))))*sin(age*3.14159)*smoothstep(.72,.93,hash(bc+vec2(5.8,2.1)));
 float fine=noise(adv*3.2);
 float hot=clamp(.015+vein*.72+open*.92+ring*.24,0.0,1.0);
 return vec2(hot,fine);
}
void vertex() { world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz; world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL); }
uniform bool caldera_clip_enabled=false;
uniform vec4 caldera_contact_bounds=vec4(0.0);
uniform vec4 caldera_visual_extent=vec4(0.0);
#include "res://shaders/caldera_geology_material.gdshaderinc"
#include "res://shaders/caldera_lithofacies.gdshaderinc"
#include "res://shaders/caldera_lava_art.gdshaderinc"
#include "res://shaders/kilauea_basalt_material.gdshaderinc"
#include "res://shaders/kilauea_lava_surface.gdshaderinc"
void fragment() {
    if(caldera_clip_enabled && caldera_radial) {
        vec2 q=world_p.xz;
        bool inside=all(greaterThanEqual(q,caldera_visual_extent.xy))&&all(lessThan(q,caldera_visual_extent.zw));
        bool contact=all(greaterThanEqual(q,caldera_contact_bounds.xy))&&all(lessThan(q,caldera_contact_bounds.zw));
        if(inside&&!contact&&radial_caldera_distance(q)>=24.0){discard;}
    }

    vec2 p=world_p.xz;
    float lava_pixel_footprint=(caldera_lava_refined||kilauea_lava_surface)?max(length(dFdx(p)),length(dFdy(p))):0.0;
    vec3 n=normalize(world_n);
    float broad=noise(p*0.036)*0.68+noise(p*0.104)*0.32;
    float patch=noise(p*0.19)*0.62+noise(p*0.59)*0.38;
    float slope=1.0-abs(n.y);
    float rock=smoothstep(0.13,0.42,slope+0.16*(patch-0.5));
    // Same soil exposure as physics, but softly feathered by fine-scale moss.
    float exposed=0.5+0.21*sin(p.x*0.19+p.y*0.28)+0.15*sin(p.x*0.43-p.y*0.17)+0.14*cos(p.x*0.08+p.y*0.14);
    float path=smoothstep(0.56,0.89,exposed+0.12*(patch-0.5));
    path*=1.0-smoothstep(0.35,0.60,slope);
    if(biome!=0){path*=0.30;}
    vec4 lith=vec4(0.0);
    vec3 survey_grade=vec3(1.0,0.0,0.0);
    if(kilauea_basalt){survey_grade=kilauea_basalt_weights(world_p,n);rock=survey_grade.y;path=survey_grade.z/max(1.0-rock,.001)/.80;}
    if(caldera_radial&&caldera_lithofacies){
        lith=lith_weights(world_p,n,radial_caldera_distance(p));
        rock=lith.y;path=lith.z/max(1.0-rock,.001);
    }else if(caldera_radial){
        vec3 geology=caldera_geology_weights(world_p,n,radial_caldera_distance(p));
        rock=geology.x;
        path=geology.y/max(1.0-rock,.001);
    }
    if(stage_index==0){path*=0.42; rock*=0.78;}
    if(stage_index==2){rock=max(rock,0.79*smoothstep(0.37,0.79,noise(p*0.14)+slope));}
    if(stage_index>=4){
        // Snow remains in gullies and on low-angle shelves; exposed alpine
        // stone appears on sharper slopes and windward crests.
        rock=max(rock,smoothstep(0.16,0.55,slope+0.17*(patch-0.5)));
        if(stage_index==5 && !distant_backdrop){rock=max(rock,0.35*smoothstep(0.56,0.88,broad+slope*0.8));}
    }
    // Texture scale in metres, not arbitrary repeats. A rotated and rescaled
    // second sample breaks photogrammetry's obvious repeating square.
    float tile=kilauea_basalt?2.421:(caldera_radial?1.5:(biome==0 ? 1.65 : (stage_index>=4 ? 1.85 : 2.45)));
    if(distant_backdrop && !(caldera_radial&&caldera_lithofacies)){tile*=2.6;}
    vec2 uv=p/tile;
    mat2 rot=mat2(vec2(0.819152,0.573576),vec2(-0.573576,0.819152));
    vec2 uv2=(rot*uv)*0.69+vec2(0.37,0.71);
    if(caldera_radial||kilauea_basalt){
        rot=mat2(vec2(.509,.861),vec2(-.861,.509));
        uv2=caldera_rotated(caldera_warp(uv));
    }
    float blend=0.23+0.50*patch;
    vec3 a=mix(texture(cover_albedo,uv).rgb,texture(cover_albedo,uv2).rgb,blend);
    vec3 na=texture(cover_normal,uv).xyz*2.0-1.0;
    vec3 nb=texture(cover_normal,uv2).xyz*2.0-1.0;
    nb.xy=transpose(rot)*nb.xy;
    vec3 cover_n=normalize(mix(na,nb,blend));
    float cover_r=mix(texture(cover_rough,uv).r,texture(cover_rough,uv2).r,blend);
    float cover_ao=1.0;
    // Snow carried onto steep faces follows the geometry rather than
    // stretching a flat world-XZ sample into vertical painted curtains.
    if(stage_index>=4 && slope>0.055){
        vec3 sw=pow(abs(n),vec3(3.0)); sw/=max(sw.x+sw.y+sw.z,0.001);
        vec2 sx=world_p.zy/tile;
        vec2 sz=world_p.xy/tile;
        float triplanar=smoothstep(0.055,0.26,slope);
        vec3 snow_tri=texture(cover_albedo,sx).rgb*sw.x+a*sw.y+texture(cover_albedo,sz).rgb*sw.z;
        float snow_r=texture(cover_rough,sx).r*sw.x+cover_r*sw.y+texture(cover_rough,sz).r*sw.z;
        vec2 nx=texture(cover_normal,sx).xy*2.0-1.0;
        vec2 nz=texture(cover_normal,sz).xy*2.0-1.0;
        vec3 perturb=vec3(0,nx.y,nx.x)*sw.x+vec3(cover_n.x,0,cover_n.y)*sw.y+vec3(nz.x,nz.y,0)*sw.z;
        perturb-=n*dot(perturb,n);
        vec3 nv=normalize((VIEW_MATRIX*vec4(normalize(n+perturb*0.6),0.0)).xyz);
        vec3 tri_n=normalize(vec3(dot(nv,TANGENT),dot(nv,BINORMAL),dot(nv,NORMAL)));
        a=mix(a,snow_tri,triplanar);
        cover_r=mix(cover_r,snow_r,triplanar);
        cover_n=normalize(mix(cover_n,tri_n,triplanar));
    }
    if(stage_index==0){
        cover_ao=mix(texture(short_grass_ao,uv).r,texture(short_grass_ao,uv2).r,blend);
        // Wet/mossy photographed undergrowth interspersed with shorter turf.
        float mixed=smoothstep(0.35,0.79,patch)*0.40;
        a=mix(a,texture(damp_albedo,p/2.1).rgb,mixed);
        cover_n=normalize(mix(cover_n,texture(damp_normal,p/2.1).xyz*2.0-1.0,mixed));
        cover_r=mix(cover_r,texture(damp_rough,p/2.1).r,mixed);
        cover_ao=mix(cover_ao,texture(damp_ao,p/2.1).r,mixed);
    } else if(stage_index==1){
        cover_ao=mix(texture(damp_ao,uv).r,texture(damp_ao,uv2).r,blend);
    } else if(stage_index==3){
        cover_ao=kilauea_basalt?mix(texture(cliff_ao,uv).r,texture(cliff_ao,uv2).r,blend):(caldera_radial?1.0:mix(texture(basalt_ao,uv).r,texture(basalt_ao,uv2).r,blend));
    }
    // Triplanar rock projects along all three axes and does not smear the
    // photogrammetry on alpine cliff faces. Normals perturb the world slope.
    vec3 b=a;
    float rock_r=cover_r;
    float rock_ao=1.0;
    vec3 rock_n=cover_n;
    // Avoid nine cliff texture lookups on every flat, grassy pixel.
    if(rock>0.012){
        vec3 w=pow(abs(n),vec3(5.0)); w/=max(w.x+w.y+w.z,0.001);
        float cliff_scale=(caldera_radial||kilauea_basalt)?2.421:((stage_index==2 || stage_index>=4) ? 4.1 : 2.45);
        if(distant_backdrop){cliff_scale*=2.8;}
        vec2 rx=world_p.zy/cliff_scale;
        vec2 ry=world_p.xz/cliff_scale;
        vec2 rz=world_p.xy/cliff_scale;
        b=texture(rock_albedo,rx).rgb*w.x+texture(rock_albedo,ry).rgb*w.y+texture(rock_albedo,rz).rgb*w.z;
        if(caldera_radial||kilauea_basalt){b=caldera_cliff_color(world_p,w,length(VERTEX));}
        rock_r=texture(rock_rough,rx).r*w.x+texture(rock_rough,ry).r*w.y+texture(rock_rough,rz).r*w.z;
        if(stage_index==3){
            rock_ao=texture(cliff_ao,rx).r*w.x+texture(cliff_ao,ry).r*w.y+texture(cliff_ao,rz).r*w.z;
            if(caldera_radial||kilauea_basalt){rock_ao=mix(rock_ao,1.0,smoothstep(21.0,66.0,length(VERTEX)));}
        }
        if(stage_index>=4){float luma=dot(b,vec3(0.2126,0.7152,0.0722)); b=mix(b,luma*vec3(0.95,1.0,1.10),0.32);}
        vec2 bx=texture(rock_normal,rx).xy*2.0-1.0;
        vec2 by=texture(rock_normal,ry).xy*2.0-1.0;
        vec2 bz=texture(rock_normal,rz).xy*2.0-1.0;
        vec3 perturb=vec3(0,bx.y,bx.x)*w.x + vec3(by.x,0,by.y)*w.y + vec3(bz.x,bz.y,0)*w.z;
        perturb-=n*dot(perturb,n);
        vec3 rock_world=normalize(n+perturb*0.8);
        vec3 rock_view=normalize((VIEW_MATRIX*vec4(rock_world,0.0)).xyz);
        rock_n=normalize(vec3(dot(rock_view,TANGENT),dot(rock_view,BINORMAL),dot(rock_view,NORMAL)));
    }
    float soil=path*(1.0-rock)*0.80;
    vec3 col=mix(a,b,rock);
    vec3 nm=normalize(mix(cover_n,rock_n,rock));
    float mixed_rough=mix(cover_r,rock_r,rock);
    if(soil>0.018){
        vec2 puv=p/(kilauea_basalt?1.5:(caldera_radial?2.0:1.45));
        vec3 loose_color=texture(path_albedo,puv).rgb;
        if(kilauea_basalt){
            vec2 pv=caldera_rotated(caldera_warp(puv));
            loose_color=mix(loose_color,texture(path_albedo,pv).rgb,.45)*vec3(.43,.39,.36);
        }
        col=mix(col,loose_color,soil);
        vec3 loose_n=texture(path_normal,puv).xyz*2.0-1.0;
        float loose_r=texture(path_rough,puv).r;
        if(kilauea_basalt){
            vec2 pv=caldera_rotated(caldera_warp(puv));
            vec3 ln=texture(path_normal,pv).xyz*2.0-1.0;
            ln.xy=transpose(rot)*ln.xy;
            loose_n=normalize(mix(loose_n,ln,.45));
            loose_r=mix(loose_r,texture(path_rough,pv).r,.45);
        }
        nm=normalize(mix(nm,loose_n,soil));
        mixed_rough=mix(mixed_rough,loose_r,soil);
    }
    if(caldera_radial&&caldera_lithofacies){
        vec2 su=caldera_rotated(caldera_warp(p/2.0)),au=caldera_rotated(caldera_warp(p/3.0));
        vec3 sn=texture(path_normal,su).xyz*2.0-1.0,an=texture(scree_normal,au).xyz*2.0-1.0;
        sn.xy=transpose(rot)*sn.xy;an.xy=transpose(rot)*an.xy;
        col=lith_albedo(a,b,texture(path_albedo,su).rgb,texture(scree_albedo,au).rgb,lith);
        nm=normalize(cover_n*lith.x+rock_n*lith.y+sn*lith.z+an*lith.w);
        mixed_rough=dot(lith,vec4(cover_r,rock_r,texture(path_rough,su).r,texture(scree_rough,au).r));
    }else if(caldera_radial){
        // Fine weathered gravel scan for the ash/sediment field, with all
        // three source channels changing together rather than a painted tint.
        float ash_weight=caldera_geology_weights(world_p,n,radial_caldera_distance(p)).z;
        vec2 auv=caldera_rotated(p/3.0);
        if(ash_weight>.015){
            col=mix(col,texture(scree_albedo,auv).rgb,ash_weight);
            vec3 ash_n=texture(scree_normal,auv).xyz*2.0-1.0;
            ash_n.xy=transpose(mat2(vec2(.509,.861),vec2(-.861,.509)))*ash_n.xy;
            nm=normalize(mix(nm,ash_n,ash_weight));
            mixed_rough=mix(mixed_rough,texture(scree_rough,auv).r,ash_weight);
        }
    }
    float ice_mix=0.0;
    float meadow_mix=0.0;
    float wet=0.0;
    if(stage_index==2){
        // Scree and limestone dominate high ridges, but short alpine meadow
        // survives on gentler low shelves and sheltered gullies.
        meadow_mix=(1.0-rock)*smoothstep(0.48,0.77,patch+0.16*(1.0-slope))*smoothstep(5.0,58.0,p.x)*0.63;
        if(distant_backdrop){meadow_mix*=0.45;}
    }
    if(stage_index>=4){
        // Match the physical ice ribbon (surface_kind), feather only its edge.
        // Wind-driven edge variation prevents a ruler-straight plastic stripe.
        float ribbon=abs(p.y-0.65*sin(p.x*0.13));
        ice_mix=(1.0-smoothstep(1.05,2.38,ribbon+0.20*(patch-0.5)))*(1.0-rock*0.40);
        // Uneven snow crust overlies the same physical ice, breaking the
        // bright paint-like stripe into convincing wind-polished patches.
        ice_mix*=0.63+0.37*smoothstep(0.25,0.79,patch);
        if(distant_backdrop){ice_mix=0.0;}
        if(stage_index==4 && distant_backdrop){
            // Lower reference-altitude shelves descend below the local
            // snowline, instead of a ruler-cut meadow boundary at X=104.
            meadow_mix=(1.0-smoothstep(29.0,48.0,world_p.y+patch*4.0))*(1.0-rock)*0.85;
        }
        if(stage_index==4 && !distant_backdrop){
            // Exactly the same four irregular tarn boundaries, levels and
            // coordinate mapping as terrain/water. Blend the submerged bed
            // and narrow wet gravel bank; never change water depth or physics.
            for(int i=0;i<4;i++){
                float d=tarn_shore(p,i);
                float shore=1.0-smoothstep(0.91,1.22,d);
                float depth_gate=1.0-smoothstep(0.08,0.80,world_p.y-tarn_levels[i]);
                wet=max(wet,shore*depth_gate);
            }
            meadow_mix=smoothstep(snow_line-6.0,snow_line+9.0,p.x+4.0*(patch-0.5))*(1.0-rock)*0.96;
            meadow_mix*=1.0-wet;
            ice_mix*=1.0-smoothstep(snow_line-3.0,snow_line+3.0,p.x);
        }
        ice_mix*=1.0-wet;
    }
    if(meadow_mix>0.015){
        vec2 muv=p/1.82;
        col=mix(col,texture(meadow_albedo,muv).rgb,meadow_mix);
        nm=normalize(mix(nm,texture(meadow_normal,muv).xyz*2.0-1.0,meadow_mix));
        mixed_rough=mix(mixed_rough,texture(meadow_rough,muv).r,meadow_mix);
    }
    if(wet>0.013){
        vec2 suv=p/1.72;
        vec3 gravel=texture(scree_albedo,suv).rgb*vec3(0.71,0.75,0.79);
        col=mix(col,gravel,wet);
        nm=normalize(mix(nm,texture(scree_normal,suv).xyz*2.0-1.0,wet));
        mixed_rough=mix(mixed_rough,max(0.34,texture(scree_rough,suv).r*0.66),wet);
    }
    if(ice_mix>0.014){
        vec2 iuv=rot*p/2.45;
        vec3 ice_sample=texture(ice_albedo,iuv).rgb;
        // Preserve the licensed glacial fracture pattern, neutralize its
        // original lake-green bias and mix in the pale compressed snow crust.
        float il=dot(ice_sample,vec3(0.2126,0.7152,0.0722));
        vec3 ice_col=mix(ice_sample,il*vec3(0.72,0.94,1.16),0.70);
        ice_col=mix(ice_col,vec3(0.26,0.36,0.45),0.28);
        col=mix(col,ice_col,ice_mix*0.88);
        vec3 inn=texture(ice_normal,iuv).xyz*2.0-1.0;
        inn.xy=transpose(rot)*inn.xy;
        nm=normalize(mix(nm,normalize(vec3(inn.xy*0.45,inn.z)),ice_mix));
        mixed_rough=mix(mixed_rough,clamp(texture(ice_rough,iuv).r,0.15,0.39),ice_mix);
    }
    NORMAL_MAP=nm*0.5+0.5;
    NORMAL_MAP_DEPTH=mix(1.0,0.68,ice_mix)*(distant_backdrop?0.35:1.0);
    ROUGHNESS=clamp(mixed_rough,0.34,1.0);
    SPECULAR=mix(0.35,0.68,ice_mix);
    AO=mix(1.0,mix(mix(cover_ao,rock_ao,rock),1.0,soil)*mix(0.94,1.0,patch),0.60);
    col*=mix(0.89,1.12,broad);
    if(biome==0){
        vec3 tint=stage_index==0?vec3(0.99,1.00,0.95):(stage_index==1?vec3(0.98,1.00,0.92):vec3(0.96,1.02,0.94));
        col*=mix(tint,vec3(1.0),max(rock,soil));
        float cloud=noise(p*0.018+vec2(wind_clock*0.025,wind_clock*0.012));
        col*=mix(0.90,1.04,smoothstep(0.28,0.78,cloud));
    }
    if(stage_index>=4){
        float powder=(1.0-rock)*(1.0-ice_mix)*(1.0-meadow_mix)*(1.0-wet);
        float snow_luma=dot(col,vec3(0.2126,0.7152,0.0722));
        col=mix(col,snow_luma*vec3(0.95,0.99,1.05),0.18*powder);
        ROUGHNESS=mix(ROUGHNESS,clamp(ROUGHNESS,0.79,0.95),powder*0.74);
        // A little wind-packed glint is physically shaded, no animated noise
        // masquerading as glitter nor gameplay changes to traction.
        SPECULAR=mix(SPECULAR,0.24,powder);
        if(stage_index==4){
            // Alpine wind crust: independent kilometre/mid-scale snow
            // fields break the repeated scenic mountain texture; actual
            // near-field roughness and tiny sastrugi normals, no collision edit.
            float windfield=noise(p*vec2(.011,.026)+vec2(17.4,8.1));
            float drift=noise(p*vec2(.062,.21)+vec2(windfield*3.0,2.4));
            float crust=smoothstep(.33,.79,drift*.64+windfield*.36);
            col*=mix(vec3(.79,.88,.99),vec3(1.05,1.04,1.01),crust)*powder + vec3(1.0-powder);
            vec2 grains=p*vec2(5.5,8.0)+vec2(drift*2.3,windfield*1.6);
            float micro=noise(grains);
            vec2 grain_grad=vec2(noise(grains+vec2(.31,0.0))-micro,noise(grains+vec2(0.0,.31))-micro);
            float crisp=1.0-smoothstep(10.0,45.0,length(VERTEX));
            vec3 packed=normalize(nm+vec3(grain_grad*.24*powder*crisp,0.0)*(distant_backdrop?0.0:1.0));
            NORMAL_MAP=packed*.5+.5;
            NORMAL_MAP_DEPTH=mix(NORMAL_MAP_DEPTH,distant_backdrop?.34:1.18,powder);
            ROUGHNESS=mix(ROUGHNESS,mix(.68,.96,crust),powder*.68);
        }
    }
    if(biome==2){
        if(caldera_radial){
            NORMAL_MAP_DEPTH*=mix(.28,1.0,1.0-smoothstep(18.0,75.0,length(VERTEX)));
            vec3 geology=caldera_geology_weights(world_p,n,radial_caldera_distance(p));
            if(!caldera_lithofacies){col=caldera_geology_grade(col,geology);ROUGHNESS=mix(ROUGHNESS,mix(.78,.97,geology.z),.38);}
            else {ROUGHNESS=mix(ROUGHNESS,.92,lith.w*.20);SPECULAR=mix(.25,.15,lith.w);}
        }else if(kilauea_basalt){
            col=kilauea_basalt_grade(col,survey_grade);
            if(kilauea_cooled_margin){
                // Recover a modest plausible older-basalt reflectance from
                // the dark scan without flattening lighter scoria contrast.
                float luminance=dot(col,vec3(.2126,.7152,.0722));
                col*=mix(2.15,1.05,smoothstep(.025,.16,luminance));
            }
            NORMAL_MAP_DEPTH*=mix(.35,1.0,1.0-smoothstep(15.0,80.0,length(VERTEX)));
            ROUGHNESS=clamp(ROUGHNESS,.67,.98);SPECULAR=.21;
        }else{col*=vec3(0.74,0.66,0.59);}
        float river=abs(p.y-8.0-2.0*sin(p.x*0.14));
        float flow=caldera_regional?(1.0-smoothstep(-.40,.38,kilauea_survey?kilauea_lava_distance(p):(caldera_radial?radial_caldera_distance(p):caldera_signed_distance(p)))):(1.0-smoothstep(1.04,1.65,river))*smoothstep(-25.0,-8.0,p.x)*(1.0-smoothstep(145.0,158.0,p.x));
        if(distant_backdrop&&caldera_regional){flow=0.0;}
        if(caldera_radial&&caldera_lava_art&&caldera_lava_refined&&!distant_backdrop){
            float bank=lava_bank_weight(p,radial_caldera_distance(p));
            if(bank>.001){
                // Solidified nonhot bank: exact SDF remains unchanged and
                // this outer dry band never writes the emission channel.
                vec2 ub=p/2.421;vec3 dry=texture(rock_albedo,ub).rgb;
                col=mix(col,lava_crust_color(dry,vec4(0.,0.,.55,0.)),bank*.88);
                ROUGHNESS=mix(ROUGHNESS,.91,bank*.72);
                NORMAL_MAP=mix(NORMAL_MAP,texture(rock_normal,ub).rgb,bank*.60);
            }
        }
        if(flow>0.008&&kilauea_survey&&kilauea_lava_surface){
            float sdf=kilauea_lava_distance(p);
            float bed=(1.-smoothstep(-.40,0.,sdf));
            if(kilauea_lava_refined){
                KilaueaCrustDetail detail=kilauea_refined_crust(p,sdf,wind_clock,lava_pixel_footprint);
                if(kilauea_cooled_margin){detail=kilauea_cooled_lobes(p,sdf,wind_clock,lava_pixel_footprint);}
                vec4 field=detail.field;
                vec2 skin_uv=p/2.421;
                vec3 scan=texture(rock_albedo,skin_uv).rgb;
                vec3 scan_n=texture(rock_normal,skin_uv).xyz*2.-1.;
                float rough_scan=texture(rock_rough,skin_uv).r;
                // Dark Rock source linear median .0114. Fresh glassy crust
                // is a calibrated visual analogue, not measured Kilauea BRDF:
                // lift scan-preserved reflectance to bounded charcoal/silver
                // gray while retaining the actual texture contrast.
                vec3 calibrated=mix(clamp(scan*5.2,vec3(.016),vec3(.17)),vec3(.075,.079,.084),.28);
                calibrated*=mix(.72,1.26,detail.plate)*mix(.83,1.16,field.z)*mix(1.,.77,detail.shell);
                float flatness=smoothstep(.44,.84,abs(n.y));
                float skin_blend=bed;
                if(kilauea_cooled_margin){
                    // Organic cooling boundary inside the exact authored
                    // hazard SDF. No new heat or collision outside it.
                    float margin_width=mix(1.5,6.0,noise(p/4.5+vec2(52.4,11.9)));
                    skin_blend*=smoothstep(0.,margin_width,max(0.,-sdf));
                    // Mixed old dark crust and fresh silver-grey lobes;
                    // retain actual scan variation and broad volcanic
                    // material changes rather than one grey painted field.
                    float macro=noise(p/65.+vec2(17.,23.))*.61+noise(p/19.+vec2(71.,36.))*.39;
                    float fresh=mix(.18,.95,smoothstep(.26,.76,macro+(field.y-.6)*.24))*mix(.48,1.,flatness);
                    vec3 cooled=clamp(scan*1.9,vec3(.012),vec3(.10))*mix(.80,1.20,field.z);
                    calibrated=mix(cooled,calibrated,fresh);
                }
                col=mix(col,mix(calibrated,vec3(.12,.024,.004),field.x),max(skin_blend,bed*field.x));
                // Keep authored hazardous slopes visible; localize the
                // strongest emission to the basin's flatter crusted floor.
                EMISSION=kilauea_crust_radiance(field)*bed*mix(.18,1.,flatness)*(kilauea_cooled_margin?1.8:1.);
                float cold_rough=mix(.40,.81,clamp(rough_scan*.55+detail.shell*.35,0.,1.));
                ROUGHNESS=mix(ROUGHNESS,mix(cold_rough,.34,field.x),skin_blend);
                vec3 crest_n=normalize(vec3(scan_n.xy*.62-detail.slope,max(.16,scan_n.z)));
                NORMAL_MAP=mix(NORMAL_MAP,normalize(mix(crest_n,vec3(0.,0.,1.),field.x*.9))*.5+.5,skin_blend);
                NORMAL_MAP_DEPTH=mix(NORMAL_MAP_DEPTH,.98*(1.-smoothstep(.16,.85,lava_pixel_footprint)),skin_blend);
                SPECULAR=mix(SPECULAR,mix(.44,.28,field.x),skin_blend);
            }else{
            vec4 field=kilauea_crust_field(p,sdf,wind_clock,lava_pixel_footprint);
            // Existing actual CC0 rock scan, sampled coherently at its 2.421m
            // source scale rather than artificial repeating flat noise.
            vec2 uv_skin=p/2.421;
            vec3 scan=texture(rock_albedo,uv_skin).rgb;
            vec3 scan_n=texture(rock_normal,uv_skin).xyz*2.-1.;
            float scan_r=texture(rock_rough,uv_skin).r;
            vec3 crust=mix(scan*.65,vec3(.025,.021,.018),.48)*mix(.74,1.24,field.z);
            col=mix(col,mix(crust,mix(vec3(.085,.012,.002),vec3(.26,.061,.008),field.y),field.x),bed);
            EMISSION=kilauea_crust_radiance(field)*bed;
            ROUGHNESS=mix(ROUGHNESS,mix(clamp(scan_r*.34+.60,.73,.96),.37,field.x),bed);
            NORMAL_MAP=mix(NORMAL_MAP,normalize(mix(scan_n,vec3(0.,0.,1.),field.x*.9))*.5+.5,bed);
            NORMAL_MAP_DEPTH=mix(NORMAL_MAP_DEPTH,.74*(1.-smoothstep(.16,.85,lava_pixel_footprint)),bed);
            SPECULAR=mix(SPECULAR,.24,bed);
            }
        }else if(flow>0.008&&kilauea_survey&&kilauea_basin_heat&&kilauea_basin_distance(p)<.38){
            float bed=(1.0-smoothstep(-.40,.38,kilauea_basin_distance(p)));
            vec2 dir=normalize(n.xz+vec2(.0001,.0002));
            vec2 q=p-dir*wind_clock*.18;
            float broad_heat=noise(q*.027+vec2(11.9,37.1));
            float fissure=noise(q*vec2(.23,.41)+vec2(noise(q*.07)*1.8,broad_heat*2.7));
            float liquid=smoothstep(.57,.84,broad_heat)*smoothstep(.42,.76,fissure);
            float glow=bed*liquid;
            col=mix(col,mix(vec3(.018,.014,.011),vec3(.29,.048,.009),liquid),bed*.87);
            EMISSION=vec3(1750.0,240.0,14.0)*glow;
            ROUGHNESS=mix(ROUGHNESS,mix(.92,.44,liquid),bed);
        }else if(flow>0.008&&caldera_radial&&caldera_lava_art){
            flow=1.0-smoothstep(-.025,caldera_lava_refined?0.0:.035,radial_caldera_distance(p));
            float footprint=caldera_lava_refined?lava_pixel_footprint:max(length(dFdx(p)),length(dFdy(p)));
            vec4 field=lava_field(p,radial_caldera_distance(p),wind_clock,footprint);
            vec2 uv_lava=lava_advected(p,wind_clock)/2.421;
            vec2 rot_lava=caldera_rotated(caldera_warp(uv_lava));
            vec3 scan=mix(texture(rock_albedo,uv_lava).rgb,texture(rock_albedo,rot_lava).rgb,.45);
            vec3 ln_a=texture(rock_normal,uv_lava).xyz*2.0-1.0,ln_b=texture(rock_normal,rot_lava).xyz*2.0-1.0;
            if(caldera_lava_refined){ln_b.xy=transpose(mat2(vec2(.509,.861),vec2(-.861,.509)))*ln_b.xy;}
            vec3 lava_n=normalize(mix(ln_a,ln_b,.45));
            if(caldera_lava_ropy){lava_n=lava_ropy_normal(p,field.z,lava_n,field.x,footprint);}
            col=mix(col,lava_crust_color(scan,field),flow);
            EMISSION=flow*(caldera_lava_radiance?lava_surface_emission(p,wind_clock,footprint,field,true):lava_emission_color(field.y)*field.x*(caldera_lava_ropy?(480.0+1960.0*field.y):(720.0+2250.0*field.y)));
            ROUGHNESS=mix(ROUGHNESS,mix(clamp(texture(rock_rough,uv_lava).r*.20+.73,.80,.96),caldera_lava_ropy?.30:.48,field.x),flow);
            NORMAL_MAP=mix(NORMAL_MAP,lava_n*.5+.5,flow*(1.0-field.x*.88));
            NORMAL_MAP_DEPTH=mix(NORMAL_MAP_DEPTH,.68*(1.0-smoothstep(.07,.34,footprint)),flow);
            SPECULAR=mix(SPECULAR,.24,flow);
        }else if(flow>0.008&&caldera_radial){
            vec2 melt=radial_molten(p,wind_clock);
            vec3 crust=mix(vec3(.024,.022,.020),vec3(.081,.051,.035),melt.y);
            col=mix(col,mix(crust,vec3(.42,.077,.009),melt.x),flow);
            EMISSION=vec3(3900.,440.,18.)*flow*pow(melt.x,1.25);
            ROUGHNESS=mix(ROUGHNESS,mix(.93,.34,melt.x),flow);
        }else if(flow>0.008){
            vec2 warped=(p+vec2(noise(p*0.49)*0.48,noise(p*0.42+vec2(6.7,2.1))*0.40))*vec2(1.72,2.05);
            warped.x-=wind_clock*0.62;
            float vein=molten_veins(warped);
            // Viscous flow deforms crust, with periodically emerging bubble crowns.
            vec2 bubble_coord=vec2(p.x*.78-wind_clock*.24,p.y*1.12);
            vec2 bc=floor(bubble_coord), bf=fract(bubble_coord)-.5;
            float age=fract(wind_clock*.41+hash(bc));
            float ring=(1.0-smoothstep(.03,.10,abs(length(bf)-mix(.045,.31,age))))*sin(age*3.14159);
            float molten=flow*clamp(.19+.81*vein+ring*.64,0.0,1.0);
            float halo=(caldera_regional?flow:(1.0-smoothstep(0.0,1.55,river)))*(0.40+0.60*noise(p*3.9));
            col=mix(col,vec3(0.105,0.028,0.008),flow*0.72);
            col=mix(col,vec3(0.42,0.085,0.012),molten*0.82);
            // Game-art approximated radiant heat, high dynamic range in the
            // physical-exposure scene; no claim of measured magma radiance.
            EMISSION=vec3(3600.0,420.0,28.0)*molten +vec3(140.0,17.0,2.0)*halo*flow;
            ROUGHNESS=mix(ROUGHNESS,0.28+0.48*(1.0-vein),flow);
        }
    }
    ALBEDO=col;
}
