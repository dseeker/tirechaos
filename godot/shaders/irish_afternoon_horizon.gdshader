shader_type sky;
// Original CC0 Rustig Koppie pure sky only, optional afternoon source.
// The lower hemisphere of a pure-sky capture is not geographic ground.
// Preserve the actual photograph through 0.18 degrees above the tangent;
// retain its real same-azimuth horizon strip for a narrow 2.6-degree band,
// then blend to the actual measured tangent-row median and ultimately
// the existing neutral lower atmospheric radiance. Never stretch a row
// through the visible groundward hemisphere. No constant
// saturated horizon swatch, mirror wall, global colour tint or fake clouds.
uniform sampler2D panorama:source_color,repeat_enable,filter_linear;
uniform vec3 lower_radiance=vec3(.225,.278,.301);
uniform float diffuse_ceiling=2.8;
void sky(){
 float v=SKY_COORDS.y;
 vec3 photo=texture(panorama,vec2(SKY_COORDS.x,min(v,.499))).rgb;
 vec3 actual_horizon=texture(panorama,vec2(SKY_COORDS.x,.499)).rgb;
 // Exact RGBE median at v=.499, measured across the original 2048px
 // tangent row. This is the atmospheric neutral value below tangent,
 // not an arbitrary or overly blue colour from the higher sky.
 vec3 tangent_radiance=vec3(.345703,.380859,.494141);
 vec3 below=mix(actual_horizon,tangent_radiance,smoothstep(.0,.045,-EYEDIR.y));
 below=mix(below,lower_radiance,smoothstep(.08,.35,-EYEDIR.y));
 vec3 c=mix(photo,below,smoothstep(.499,.510,v));
 if(AT_CUBEMAP_PASS){float peak=max(c.r,max(c.g,c.b));c*=min(1.0,diffuse_ceiling/max(.001,peak));}
 COLOR=min(c,vec3(40.0));
}
