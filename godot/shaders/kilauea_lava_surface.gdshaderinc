// Authored hot crust shading on surveyed terrain. SDF, measured terrain,
// collision and authored hazards unchanged. No new texture samplers.
// Lava is illustrative gameplay art, not historical eruption observation.
uniform bool kilauea_lava_surface=false;
vec4 kilauea_crust_field(vec2 p,float signed_distance,float clock,float footprint) {
    // Flow along a stable, coherent world axis; no grid-cell discontinuity.
    vec2 axis=normalize(vec2(.86,.51));
    vec2 chart=vec2(dot(p,axis),dot(p,vec2(-axis.y,axis.x)));
    chart.x-=clock*.24;
    float large=noise(chart/vec2(11.0,6.0)+vec2(11.9,37.1));
    float lobe=noise(chart/vec2(3.1,1.3)+vec2(41.8,13.3));
    float warp=noise(chart/vec2(2.4,.83)+vec2(61.5,9.7))-.5;
    float fine=noise(vec2(chart.x/.85,(chart.y+warp*.45)/.28)+vec2(27.1,7.4));
    fine=mix(fine,.5,smoothstep(.10,.48,footprint));
    float heat=large*.56+lobe*.34+fine*.10;
    float opening=smoothstep(.59,.83,heat);
    float phase=chart.x*3.1+warp*3.9+sin(chart.y*1.35+lobe*2.7)*1.8;
    float fold=pow(.5+.5*cos(phase),2.3);
    fold=mix(fold,.5,smoothstep(.16,.85,footprint));
    float aa=.045+clamp(footprint*.065,0.,.16);
    float fracture=(1.-smoothstep(.055,.055+aa,abs(cos(phase))))*smoothstep(.43,.75,heat);
    fracture*=1.-smoothstep(.12,1.2,footprint);
    // Fewer ephemeral bubble crowns and no sharp sub-pixel flicker.
    vec2 cell=floor(chart/.8),local=fract(chart/.8)-.5;
    float age=fract(clock*.28+hash(cell+vec2(7.,81.)));
    float ring=(1.-smoothstep(.016,.052+aa,abs(length(local)-mix(.045,.15,age))))*sin(age*3.14159265);
    ring*=smoothstep(.90,.99,hash(cell+vec2(26.,79.)))*opening*(1.-smoothstep(.10,.45,footprint));
    float inside=smoothstep(.02,1.0,max(0.,-signed_distance));
    float exposed=clamp(opening*.85+fracture*.35+ring*.20,0.,1.)*inside;
    float temp=clamp(.42+.51*heat+.17*opening,0.,1.);
    return vec4(exposed,temp,fold,ring);
}
vec3 kilauea_crust_radiance(vec4 field){
    // Fixed scene-linear radiance envelope, isolated emissive openings.
    // Approximate fictional incandescent rock, not measured temperature.
    vec3 hue=mix(vec3(1.,.064,.004),vec3(1.,.34,.036),smoothstep(.49,.94,field.y));
    return hue*field.x*mix(1050.,2600.,field.y);
}

// Refined after actual first Forward+ review: coherent irregular plates,
// restrained hot rinds and visible cooled charcoal/silver-gray crust.
uniform bool kilauea_lava_refined=false;
struct KilaueaCrustDetail { vec4 field; vec2 slope; float plate; float shell; };
vec2 kilauea_plate_edge(vec2 p){
    vec2 cell=floor(p),f=fract(p);
    float a=100.,b=100.,plate=0.;
    for(int j=-1;j<=1;j++){
        for(int i=-1;i<=1;i++){
            vec2 k=cell+vec2(float(i),float(j));
            vec2 v=vec2(float(i),float(j))+vec2(.12)+vec2(hash(k),hash(k+vec2(71.,37.)))*.76-f;
            float d=dot(v,v);
            if(d<a){b=a;a=d;plate=hash(k+vec2(43.,89.));}
            else if(d<b){b=d;}
        }
    }
    return vec2(sqrt(b)-sqrt(a),plate);
}
KilaueaCrustDetail kilauea_refined_crust(vec2 p,float signed_distance,float clock,float footprint){
    vec2 axis=normalize(vec2(.86,.51)),side=vec2(-axis.y,axis.x);
    vec2 chart=vec2(dot(p,axis),dot(p,side));chart.x-=clock*.16;
    float broad=noise(chart/vec2(15.,9.)+vec2(11.9,37.1));
    float lobe=noise(chart/vec2(3.9,1.9)+vec2(41.8,13.3));
    vec2 warp=vec2(noise(chart/vec2(4.4,2.1)+vec2(61.5,9.7)),noise(chart/vec2(3.2,1.8)+vec2(17.5,39.7)))-.5;
    vec2 plate=kilauea_plate_edge((chart+warp*1.35)/vec2(3.9,2.6));
    float heat=broad*.66+lobe*.34;
    float width=mix(.018,.055,smoothstep(.42,.82,heat));
    float aa=clamp(footprint*.065,.006,.15);
    float seam=(1.-smoothstep(max(.001,width-aa),width+aa,plate.x))*min(1.,width/max(aa,.001));
    float fissure=seam*smoothstep(.42,.72,heat+plate.y*.09);
    // Rare overturns, strongly localized by both the broad heat field
    // and independent metre-scale lobe structure.
    float opening=smoothstep(.69,.88,heat)*smoothstep(.59,.82,lobe);
    float inside=smoothstep(.02,1.0,max(0.,-signed_distance));
    float exposed=clamp(fissure*.92+opening*.75,0.,1.)*inside;
    float temp=clamp(.46+.49*heat+.12*opening,0.,1.);
    float shell=(1.-smoothstep(.035,.22,plate.x));
    float curved=chart.y*1.9+plate.y*6.28+lobe*2.7;
    float phase=chart.x*4.1+warp.x*5.4+sin(curved)*1.5+plate.y*6.28;
    float crest=.5+.5*cos(phase);
    float relief=1.-smoothstep(.11,.88,footprint);
    float fade_plate=smoothstep(.05,.24,plate.x);
    float fold=mix(.5,pow(crest,2.25),relief*fade_plate);
    // Bounded analytic tangent derivative of the visible folded height:
    // shading-only 7.5cm crest, not collision or new mesh geometry.
    float deriv=-1.125*sin(phase)*pow(max(crest,.001),1.25);
    vec2 slope=(axis*4.1+side*(2.85*cos(curved)))*deriv*.075*relief*fade_plate;
    return KilaueaCrustDetail(vec4(exposed,temp,fold,0.),slope,plate.y,shell);
}

// Matched review: organic, nonperiodic flow bands and mixed cooled crust,
// using the prior cellular field only as a subordinate fracture cue.
uniform bool kilauea_cooled_margin=false;
KilaueaCrustDetail kilauea_cooled_lobes(vec2 p,float signed_distance,float clock,float footprint){
    vec2 axis=normalize(vec2(.86,.51)),side=vec2(-axis.y,axis.x);
    vec2 chart=vec2(dot(p,axis),dot(p,side));chart.x-=clock*.16;
    float broad=noise(chart/vec2(17.,8.)+vec2(11.9,37.1));
    float lobe=noise(chart/vec2(4.2,1.35)+vec2(41.8,13.3));
    vec2 warp=vec2(noise(chart/vec2(4.4,2.1)+vec2(61.5,9.7)),noise(chart/vec2(3.2,1.8)+vec2(17.5,39.7)))-.5;
    vec2 warped=chart+warp*4.6;
    float flow_band=noise(warped/vec2(4.4,1.25)+vec2(27.5,49.7));
    float broken=noise(warped/vec2(1.7,.66)+vec2(91.4,15.2));
    float heat=broad*.56+lobe*.29+flow_band*.15;
    vec2 plate=kilauea_plate_edge((warped+vec2(flow_band*2.,lobe*.7))/vec2(4.8,2.5));
    float width=mix(.018,.047,smoothstep(.42,.82,heat));
    float aa=clamp(footprint*.066,.006,.15);
    float segment=smoothstep(.36,.74,broken+heat*.10);
    // Discontinuous bent lobe contours dominate; the cellular cue is
    // weaker and only sporadic, not a closed repeating cracked-tile grid.
    float lobe_edge=(1.-smoothstep(.018,.046+aa,abs(flow_band-.56)))*min(1.,.04/max(aa,.001));
    float split_edge=(1.-smoothstep(max(.001,width-aa),width+aa,plate.x))*min(1.,width/max(aa,.001));
    float fissure=(lobe_edge*.75+split_edge*.34)*segment*smoothstep(.40,.70,heat+broken*.08);
    float opening=smoothstep(.71,.89,heat)*smoothstep(.61,.84,lobe)*smoothstep(.47,.80,broken);
    float inside=smoothstep(.02,1.0,max(0.,-signed_distance));
    float exposed=clamp(fissure*.92+opening*.95,0.,1.)*inside;
    float temp=clamp(.46+.50*heat+.13*opening,0.,1.);
    float shell=1.-smoothstep(.025,.16,abs(flow_band-.56));
    float curve=warped.y*1.6+flow_band*4.8+lobe*2.7;
    float phase=warped.x*3.2+sin(curve)*2.1+noise(warped/vec2(2.6,.83)+vec2(34.,71.))*7.5;
    float crest=.5+.5*cos(phase);
    float relief=1.-smoothstep(.11,.88,footprint);
    float fold_gate=smoothstep(.20,.75,lobe)*smoothstep(.05,.20,abs(flow_band-.56))*relief;
    float fold=mix(.5,pow(crest,2.25),fold_gate);
    float deriv=-1.125*sin(phase)*pow(max(crest,.001),1.25);
    vec2 slope=(axis*3.2+side*(3.36*cos(curve)))*deriv*.09*fold_gate;
    return KilaueaCrustDetail(vec4(exposed,temp,fold,0.),slope,flow_band,shell);
}
