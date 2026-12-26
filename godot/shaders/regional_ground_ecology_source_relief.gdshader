shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D plant_color: source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D plant_normal: hint_normal,filter_linear_mipmap_anisotropic;
uniform bool use_normal=false;
uniform float height_m=.3;
uniform float wind_response=.7;
uniform float clock=0.0;
uniform vec3 tire_position=vec3(-999.0);
uniform float tire_motion=0.0;
uniform float base_dark=.82;
uniform float alpha_cutoff=.34;
uniform float leaf_gain=1.2;
uniform float leaf_backlight=.10;
varying float blade_weight;
varying vec3 variation;
void vertex(){
 vec3 origin=MODEL_MATRIX[3].xyz;
 blade_weight=clamp(VERTEX.y/max(height_m,.025),0.0,1.0);
 variation=INSTANCE_CUSTOM.rgb;
 float wind=(sin(origin.x*.21+origin.z*.18-clock*1.5+variation.r*6.28)+.32*sin(origin.z*.51+clock*2.7));
 float near_tire=1.0-smoothstep(.12,1.15,length(origin.xz-tire_position.xz));
 VERTEX.x+=height_m*.09*wind*wind_response*blade_weight*blade_weight;
 VERTEX.z+=height_m*.04*wind*wind_response*blade_weight;
 VERTEX.y-=near_tire*tire_motion*height_m*.44*blade_weight;
}
void fragment(){
 vec4 tex=texture(plant_color,UV);
 ALPHA=tex.a;
 ALPHA_SCISSOR_THRESHOLD=alpha_cutoff;
 // Actual photographed/source color. Low stems are naturally dark
 // inside their own canopy; no projected terrain stripes or fake discs.
 vec3 moisture=mix(vec3(.99,.97,.90),vec3(.90,1.0,.93),variation.g);
 ALBEDO=clamp(tex.rgb*min(leaf_gain,1.05)*mix(min(base_dark,.68),1.0,smoothstep(.04,.55,blade_weight))*mix(.92,1.06,variation.r)*moisture,vec3(0.),vec3(1.));
 BACKLIGHT=ALBEDO*leaf_backlight;
 ROUGHNESS=.84;
 SPECULAR=.20;
 if(!FRONT_FACING){NORMAL=-NORMAL;}
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,.38));
 if(use_normal){NORMAL_MAP=texture(plant_normal,UV).rgb;NORMAL_MAP_DEPTH=.68;}
}
