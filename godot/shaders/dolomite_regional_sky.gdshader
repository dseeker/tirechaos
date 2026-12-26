shader_type sky;
// Equivalent optical correction to the real Irish horizon audit. Preserve
// unwarped original upper HDR direction and remove mirrored lower cloud wall.
uniform sampler2D panorama:source_color,repeat_enable,filter_linear;
uniform vec3 horizon_radiance=vec3(.385,.450,.462);
uniform vec3 lower_radiance=vec3(.225,.278,.301);
uniform float diffuse_ceiling=2.8;
void sky(){
 float up=EYEDIR.y;
 vec3 photo=texture(panorama,SKY_COORDS).rgb;
 vec3 aerial=mix(horizon_radiance,lower_radiance,smoothstep(.03,.70,-up));
 float sky_weight=1.0-smoothstep(.460,.486,SKY_COORDS.y);
 vec3 c=mix(aerial,photo,sky_weight);
 if(AT_CUBEMAP_PASS){float peak=max(c.r,max(c.g,c.b));c*=min(1.0,diffuse_ceiling/max(.001,peak));}
 COLOR=min(c,vec3(40.0));
}
