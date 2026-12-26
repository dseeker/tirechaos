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
varying vec3 variation;
void vertex(){
 vec3 origin=MODEL_MATRIX[3].xyz;
 blade_weight=clamp(VERTEX.y/max(height_m,.025),0.0,1.0);
 variation=INSTANCE_CUSTOM.rgb;
 float wind=sin(origin.x*.21+origin.z*.18-clock*1.5+variation.r*6.28)+.32*sin(origin.z*.51+clock*2.7);
 float near_tire=1.0-smoothstep(.12,1.15,length(origin.xz-tire_position.xz));
 VERTEX.x+=height_m*.09*wind*blade_weight*blade_weight;
 VERTEX.z+=height_m*.04*wind*blade_weight;
 VERTEX.y-=near_tire*tire_motion*height_m*.44*blade_weight;
 float keep=1.0-smoothstep(fade_range.x,fade_range.y,distance(origin.xz,CAMERA_POSITION_WORLD.xz));
 // Deterministic geometric contraction into actual turf, never alpha
 // fade or temporal dither. Batch culling happens well after zero height.
 VERTEX*=keep;
 VERTEX.y-=.03*(1.0-keep);
}
void fragment(){
 vec4 tex=texture(plant_color,UV);
 ALPHA=tex.a;
 ALPHA_SCISSOR_THRESHOLD=.34;
 vec3 moisture=mix(vec3(.99,.97,.90),vec3(.92,1.0,.95),variation.g);
 ALBEDO=tex.rgb*mix(.68,1.0,smoothstep(.04,.55,blade_weight))*mix(.92,1.06,variation.r)*moisture;
 vec2 orm=texture(plant_orm,UV).rg;
 AO=mix(1.0,orm.r,.48);
 ROUGHNESS=clamp(orm.g,.72,.99);
 SPECULAR=.20;
 BACKLIGHT=ALBEDO*vec3(.19,.27,.12)*blade_weight;
 if(!FRONT_FACING){NORMAL=-NORMAL;}
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,.38));
 NORMAL_MAP=texture(plant_normal,UV).rgb;
 NORMAL_MAP_DEPTH=.65;
}
