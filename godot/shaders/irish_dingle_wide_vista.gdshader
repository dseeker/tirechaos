shader_type spatial;
render_mode cull_back, diffuse_burley;
// Neutral exterior surface receipt only; no geographic land-cover claim.
// Nearest categorical official WBM, no near-shore or gameplay water claim.
uniform sampler2D water_classes : filter_nearest, repeat_disable;
varying vec3 world_p;
varying vec3 world_n;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec2 uv=((world_p.xz+8192.0)/32.0+0.5)/513.0;
 float k=round(texture(water_classes,uv).r*255.0);
 float rock=smoothstep(.15,.55,1.0-normalize(world_n).y);
 vec3 ground=mix(vec3(.19,.24,.125),vec3(.26,.265,.24),rock);
 ALBEDO=k>0.5?vec3(.048,.108,.14):ground;
 ROUGHNESS=k>0.5?.24:.88;
 METALLIC=0.0;
}
