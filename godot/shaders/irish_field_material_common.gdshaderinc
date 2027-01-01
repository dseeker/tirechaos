#include "res://shaders/regional_landcover_common.gdshaderinc"
// New source-backed field mask bands in the same actual padded weight
// atlas. Only grass material proportions change; existing earth and
// wetbed weights never change. Shared seed field, not painted hedges.
uniform bool irish_field_distance_review=false;
uniform vec2 irish_field_meadow_origin=vec2(0.);
uniform vec2 irish_field_opening_origin=vec2(0.);
vec4 meadow_field_sample(vec3 p){
 vec2 uv=clamp((p.xz-irish_meadow_min)/irish_meadow_span,vec2(0.),vec2(1.));
 vec4 field=texture(landcover_weights,(irish_field_meadow_origin+uv*(irish_meadow_size-1.)+.5)/irish_atlas_size);
 float near_mix=smoothstep(-20.,-12.,p.x)*(1.-smoothstep(135.,200.,p.x))*(1.-smoothstep(95.,140.,abs(p.z)));
 if(near_mix>0.){
  vec2 near_uv=clamp((p.xz-irish_opening_min)/irish_opening_span,vec2(0.),vec2(1.));
  vec4 near_field=texture(landcover_weights,(irish_field_opening_origin+near_uv*(irish_opening_size-1.)+.5)/irish_atlas_size);
  field=mix(field,near_field,near_mix);
 }
 vec2 maximum=irish_meadow_min+irish_meadow_span;
 vec2 outside=max(max(irish_meadow_min-p.xz,p.xz-maximum),vec2(0.));
 float coverage=1.-smoothstep(0.,160.,length(outside));
 float sampled_weight=dot(field.rgb,vec3(1.));
 float moisture=clamp(field.a/max(sampled_weight,.001),0.,1.);
 return vec4(field.rgb*coverage,moisture);
}
vec4 meadow_field_weights(vec4 w,vec3 p,float distance_m){
 vec4 field=meadow_field_sample(p);
 float source_sum=dot(field.rgb,vec3(1.));
 float coverage=clamp(source_sum,0.,1.);
 if(coverage<=.001)return w;
 vec3 types=field.rgb/max(source_sum,.001);
 float grass_sum=w.x+w.y;
 if(grass_sum<=.001)return w;
 // Real measured source turf materials differ in luminance and foliage
 // density. Grazed = short grass scan; lush = Grass001 scan; rough =
 // physically varying mix responding to actual moisture, not brown paint.
 float dense=dot(types,vec3(.08,.50,.94));
 dense=clamp(dense+(field.a-.5)*mix(.16,.36,types.y),.035,.97);
 float protect_earth=1.-smoothstep(.055,.30,w.z+w.w);
 // Actual source type masks have physical DIRT holes. Do not recolor dry
 // terrain to conceal checker patterns: suppress long-range field type
 // contrast continuously while preserving the original physical mask.
 float detail_range=irish_field_distance_review?1.-smoothstep(85.,230.,distance_m):1.;
 vec2 mixed=mix(w.xy,grass_sum*vec2(1.-dense,dense),coverage*protect_earth*detail_range);
 return vec4(mixed,w.zw);
}
// Keep physically metric source texture frequency and real mip selection.
// Previous broad artificial footprint reached 9x by 85m, obscuring all
// mid-distance source detail; still use mip derivatives and 5x distant
// footprint to avoid shimmer. Native/Compatibility explicit new variant.
float meadow_field_foot(float d){
 float detail=1.+4.*smoothstep(22.,135.,d);
 if(!irish_field_distance_review)return detail;
 // Match existing stock 9x anti-shimmer footprint at long range,
 // retain actual near source texture derivatives and normal/ORM detail.
 float stock=1.+8.*smoothstep(12.,85.,d);
 return mix(detail,stock,smoothstep(35.,90.,d));
}
float meadow_field_normal_gain(vec4 w){
 float grass=max(.001,w.x+w.y);
 float dense=w.y/grass;
 float rough_mix=1.-abs(2.*dense-1.);
 // Calibrated modest near source normal depth, no painted shadows.
 return 1.+grass*(.20*rough_mix+.13*dense);
}

// Actual geographically aligned satellite spectral signal in existing atlas.
// No new sampler, no source RGB pasted as ground, no new physics.
// Source is 10 m; its exact signal is masked on 5 m physical subcells.
uniform bool irish_satellite_macro_active=false;
uniform vec2 irish_satellite_macro_origin=vec2(0.);
vec3 meadow_satellite_macro_grade(vec3 base,vec3 p,float d,bool web,vec4 w,float wet){
 vec3 legacy=macro_grade(base,p,d,web);
 if(!irish_satellite_macro_active || wet>0. || w.z+w.w>=.25)return legacy;
 vec2 f=(p.xz-vec2(-160.,-480.))/vec2(5.);
 vec2 outside=max(max(-f,f-vec2(288.,192.)),vec2(0.));
 if(length(outside)>0.)return legacy;
 vec2 edge=min(f,vec2(288.,192.)-f);
 vec4 value=texture(landcover_weights,(irish_satellite_macro_origin+clamp(f,vec2(.5),vec2(287.5,191.5)))/irish_atlas_size);
 float field=clamp(dot(meadow_field_sample(p).rgb,vec3(1.)),0.,1.);
 float protect=1.-smoothstep(.035,.25,w.z+w.w);
 float coverage=value.a*field*protect*smoothstep(0.,4.,min(edge.x,edge.y))*mix(.32,1.,smoothstep(8.,65.,d));
 if(coverage<=.001)return legacy;
 vec3 signal=value.rgb*2.-1.;
 vec3 sat=base*(1.+.33*signal.r)*vec3(1.-.12*signal.g,1.+.13*signal.g,1.-.07*signal.g+.06*signal.b);
 float lum=dot(sat,vec3(.2126,.7152,.0722));
 sat=mix(sat,vec3(lum),web?.10:.06)*(web?.76:1.);
 return mix(legacy,sat,coverage);
}

// Actual source dry turf only: preserve every raw exposed-earth weight, the
// physical wetbed/bank, non-field cells, distant earth and real exterior.
uniform bool irish_natural_turf_color_review=false;
vec3 meadow_natural_turf_color(vec3 base,vec3 p,float d,vec4 raw_weights,float wet,float damp){
 if(!irish_natural_turf_color_review || distant_backdrop || wet>0. || damp>0.)return base;
 vec2 outside=max(max(irish_meadow_min-p.xz,p.xz-(irish_meadow_min+irish_meadow_span)),vec2(0.));
 if(length(outside)>0.)return base;
 vec4 field=meadow_field_sample(p);
 float field_sum=dot(field.rgb,vec3(1.));
 float coverage=smoothstep(.95,.995,field_sum)*(1.-smoothstep(.003,.025,raw_weights.z+raw_weights.w))*(1.-smoothstep(100.,230.,d));
 if(coverage<=.001)return base;
 vec3 ref=base*vec3(.91,.97,1.08);
 float lum0=dot(base,vec3(.2126,.7152,.0722)),lum1=dot(ref,vec3(.2126,.7152,.0722));
 ref*=lum0/max(.001,lum1);
 ref*=mix(.98,.89,field.a);
 return mix(base,ref,coverage);
}
