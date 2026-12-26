// Native mapped-source-only material sampling. Legacy shaders unchanged.
uniform sampler2D mapped_landcover_weights:filter_linear_mipmap_anisotropic,repeat_disable;
vec4 mapped_cover_weights(vec3 p){
 vec4 w=texture(mapped_landcover_weights,cover_field_uv(p));
 // Actual measured class raster stops at its published source envelope.
 // Do not extrapolate a narrow edge pixel for kilometres of visual apron.
 vec2 edge=max(landcover_min-p.xz,p.xz-(landcover_min+landcover_span));
 float outside=length(max(edge,vec2(0)));
 vec4 scenic=vec4(.62,.27,.09,.02);
 w=mix(w,scenic,smoothstep(8.0,95.0,outside));
 return w/max(.01,dot(w,vec4(1.0)));
}
