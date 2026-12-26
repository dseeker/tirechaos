// Same actual source aerial scans and baseline luminance calibration.
// Normalize measured source chroma, vary only genuine grassy habitat,
// preserving the original local luminance. No scene-wide tint.
vec3 unified_sward_macro(vec3 base,vec3 p,float distance_m,vec4 w){
 vec2 macro_p=p.xz+12.0*(vec2(cover_noise(p.xz*.014),cover_noise(p.xz*.014+7.13))-.5);
 vec3 m15=texture(macro_15,terrain_uv(macro_p,15.0,.38)).rgb;
 vec3 m90=texture(macro_90,terrain_uv(macro_p,90.0,-.66)).rgb;
 vec3 luma=vec3(.2126,.7152,.0722);
 float l15=dot(m15,luma),l90=dot(m90,luma);
 float small=clamp(l15/.126-1.0,-.55,.55);
 float broad=clamp(l90/.074-1.0,-.55,.55);
 float influence=mix(.17,.43,smoothstep(12.0,160.0,distance_m));
 vec3 c=base*(1.0+(.50*small+.50*broad)*influence);
 float lum=dot(c,luma);
 c=mix(c,vec3(lum),.18)*vec3(.91,1.0,.94);
 vec3 ratio15=(m15/max(l15,.005))/(vec3(.17073667,.12280837,.02813377)/.12615855);
 vec3 ratio90=(m90/max(l90,.005))/(vec3(.08391590,.07879190,.01408982)/.07493545);
 vec3 ratio=clamp(mix(ratio15,ratio90,.45),vec3(.78),vec3(1.22));
 float habitat=smoothstep(.38,.86,w.x+w.y*.72)*(1.0-smoothstep(.20,.60,w.w));
 vec3 adjusted=c*mix(vec3(1.0),ratio,.28*habitat*smoothstep(18.0,95.0,distance_m));
 return adjusted*dot(c,luma)/max(.0001,dot(adjusted,luma));
}
