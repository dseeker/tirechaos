shader_type sky;
// Preserve all photographed sky azimuths and solar direction. The asset's
// optical-probe lower half is vertically mirrored/smeared by the source.
// Real cameras see the actual landscape, with physically neutral aerial
// extinction below the tangent horizon, never that non-sky imagery.
uniform sampler2D panorama:source_color,repeat_enable,filter_linear;
uniform vec3 horizon_radiance=vec3(.385,.450,.462);
uniform vec3 lower_radiance=vec3(.225,.278,.301);
uniform float diffuse_ceiling=2.8;
// Native opt-in calibrated indirect radiance only, never the visible panorama.
uniform float irish_film_ibl_balance=1.;
void sky(){
 float up=EYEDIR.y;
 // Use only the source coordinate itself; clamping the last row would
 // vertically stretch cloud colors into the previously rejected wall.
 vec3 photo=texture(panorama,SKY_COORDS).rgb;
 vec3 aerial=mix(horizon_radiance,lower_radiance,smoothstep(.03,.70,-up));
 // Smoothly remove all photo contribution in the 2.5-degree groundward
 // band and retain unwarped direction samples above 7.2 degrees.
 float sky_weight=1.0-smoothstep(.460,.486,SKY_COORDS.y);
 vec3 c=mix(aerial,photo,sky_weight);
 if(AT_CUBEMAP_PASS){float peak=max(c.r,max(c.g,c.b));c*=min(1.0,diffuse_ceiling/max(.001,peak));c*=irish_film_ibl_balance;}
 COLOR=min(c,vec3(40.0));
}
