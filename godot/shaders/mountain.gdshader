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
void vertex() { world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz; world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL); }
void fragment() {
    vec2 p=world_p.xz;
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
    float tile=biome==0 ? 1.65 : (stage_index>=4 ? 1.85 : 2.45);
    if(distant_backdrop){tile*=2.6;}
    vec2 uv=p/tile;
    mat2 rot=mat2(vec2(0.819152,0.573576),vec2(-0.573576,0.819152));
    vec2 uv2=(rot*uv)*0.69+vec2(0.37,0.71);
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
        cover_ao=mix(texture(basalt_ao,uv).r,texture(basalt_ao,uv2).r,blend);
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
        float cliff_scale=(stage_index==2 || stage_index>=4) ? 4.1 : 2.45;
        if(distant_backdrop){cliff_scale*=2.8;}
        vec2 rx=world_p.zy/cliff_scale;
        vec2 ry=world_p.xz/cliff_scale;
        vec2 rz=world_p.xy/cliff_scale;
        b=texture(rock_albedo,rx).rgb*w.x+texture(rock_albedo,ry).rgb*w.y+texture(rock_albedo,rz).rgb*w.z;
        rock_r=texture(rock_rough,rx).r*w.x+texture(rock_rough,ry).r*w.y+texture(rock_rough,rz).r*w.z;
        if(stage_index==3){rock_ao=texture(cliff_ao,rx).r*w.x+texture(cliff_ao,ry).r*w.y+texture(cliff_ao,rz).r*w.z;}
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
        vec2 puv=p/1.45;
        col=mix(col,texture(path_albedo,puv).rgb,soil);
        nm=normalize(mix(nm,texture(path_normal,puv).xyz*2.0-1.0,soil));
        mixed_rough=mix(mixed_rough,texture(path_rough,puv).r,soil);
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
        col*=vec3(0.74,0.66,0.59);
        float river=abs(p.y-8.0-2.0*sin(p.x*0.14));
        float flow=(1.0-smoothstep(1.04,1.65,river))*smoothstep(-25.0,-8.0,p.x)*(1.0-smoothstep(145.0,158.0,p.x));
        if(flow>0.008){
            vec2 warped=(p+vec2(noise(p*0.49)*0.48,noise(p*0.42+vec2(6.7,2.1))*0.40))*vec2(1.72,2.05);
            warped.x-=wind_clock*0.62;
            float vein=molten_veins(warped);
            // Viscous flow deforms crust, with periodically emerging bubble crowns.
            vec2 bubble_coord=vec2(p.x*.78-wind_clock*.24,p.y*1.12);
            vec2 bc=floor(bubble_coord), bf=fract(bubble_coord)-.5;
            float age=fract(wind_clock*.41+hash(bc));
            float ring=(1.0-smoothstep(.03,.10,abs(length(bf)-mix(.045,.31,age))))*sin(age*3.14159);
            float molten=flow*clamp(.19+.81*vein+ring*.64,0.0,1.0);
            float halo=(1.0-smoothstep(0.0,1.55,river))*(0.40+0.60*noise(p*3.9));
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
