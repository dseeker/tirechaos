shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D plant_color:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D plant_normal:hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D plant_orm:filter_linear_mipmap_anisotropic;
uniform float height_m=.08;
uniform vec2 fade_range=vec2(19.,32.);
uniform float clock=0.0;
uniform vec3 tire_position=vec3(-999.);
uniform float tire_motion=0.0;
varying float blade_weight;
varying vec4 variation;
varying vec3 canopy_up_view;
void vertex(){
 vec3 origin=MODEL_MATRIX[3].xyz;
 blade_weight=clamp(VERTEX.y/max(height_m,.025),0.0,1.0);
 variation=INSTANCE_CUSTOM;
 canopy_up_view=normalize(mat3(VIEW_MATRIX)*normalize(MODEL_MATRIX[1].xyz));
 float wind=sin(origin.x*.21+origin.z*.18-clock*1.5+variation.r*6.28)+.32*sin(origin.z*.51+clock*2.7);
 float near_tire=1.0-smoothstep(.12,1.15,length(origin.xz-tire_position.xz));
 VERTEX.x+=height_m*.09*wind*blade_weight*blade_weight;
 VERTEX.z+=height_m*.04*wind*blade_weight;
 VERTEX.y-=near_tire*tire_motion*height_m*.44*blade_weight;
 float keep=1.0-smoothstep(fade_range.x,fade_range.y,distance(origin.xz,CAMERA_POSITION_WORLD.xz));
 // Deterministic geometric contraction into actual turf, never alpha
 // fade or temporal dither. Batch culling happens well after zero height.
 float root_height=height_m*length(MODEL_MATRIX[1].xyz);
 float tall=smoothstep(.075,.165,root_height);
 // Retain broad low pasture coverage during transition, with natural
 // taller patches. All roots and physical source placement unchanged.
 VERTEX.xz*=mix(1.40,1.22,tall)*sqrt(keep);
 VERTEX.y*=mix(.68,.92,tall)*keep;
 VERTEX.y-=.03*(1.0-keep);
}
void fragment(){
 vec4 tex=texture(plant_color,UV);
 ALPHA=tex.a;
 ALPHA_SCISSOR_THRESHOLD=.34;
 // Per-root gain derived from measured opaque source leaflet luminance
 // and actual local source ground cover weights. Scalar only: preserve
 // the photographed leaf RGB/chroma and actual dead-stem detail.
 float gain=clamp(variation.a*2.5,.90,2.5);
 ALBEDO=clamp(tex.rgb*gain*mix(.84,1.0,smoothstep(.04,.55,blade_weight))*mix(.96,1.04,variation.r),vec3(0.0),vec3(.90));
 vec2 orm=texture(plant_orm,UV).rg;
 AO=mix(1.0,orm.r,.48);
 ROUGHNESS=clamp(orm.g,.72,.99);
 SPECULAR=.20;
 BACKLIGHT=ALBEDO*vec3(.30,.42,.19)*blade_weight;
 if(!FRONT_FACING){NORMAL=-NORMAL;}
 NORMAL=normalize(mix(NORMAL,canopy_up_view,.74));
 NORMAL_MAP=texture(plant_normal,UV).rgb;
 NORMAL_MAP_DEPTH=.38;
}
