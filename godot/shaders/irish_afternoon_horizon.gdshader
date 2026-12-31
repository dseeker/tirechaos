shader_type sky;
// Original CC0 Rustig Koppie pure sky only, optional afternoon source.
// The lower hemisphere of a pure-sky capture is not geographic ground.
// Preserve the actual photograph through 0.9 degrees above the tangent;
// retain its real same-azimuth horizon strip, then blend gently below the
// tangent to the existing neutral lower atmospheric radiance. No constant
// saturated horizon swatch, mirror wall, global colour tint or fake clouds.
uniform sampler2D panorama:source_color,repeat_enable,filter_linear;
uniform vec3 lower_radiance=vec3(.225,.278,.301);
uniform float diffuse_ceiling=2.8;
void sky(){
 float v=SKY_COORDS.y;
 vec3 photo=texture(panorama,vec2(SKY_COORDS.x,min(v,.495))).rgb;
 vec3 actual_horizon=texture(panorama,vec2(SKY_COORDS.x,.495)).rgb;
 vec3 below=mix(actual_horizon,lower_radiance,smoothstep(.0,.35,-EYEDIR.y));
 vec3 c=mix(photo,below,smoothstep(.494,.515,v));
 if(AT_CUBEMAP_PASS){float peak=max(c.r,max(c.g,c.b));c*=min(1.0,diffuse_ceiling/max(.001,peak));}
 COLOR=min(c,vec3(40.0));
}
