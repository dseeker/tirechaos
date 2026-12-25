shader_type sky;
// Use the photographed clouds for the sky, but replace the panorama's black
// lower hemisphere with the atmospheric horizon surrounding the downhill map.
uniform sampler2D panorama:source_color,filter_linear,repeat_enable;
uniform vec4 horizon:source_color=vec4(.47,.58,.64,1.0);
void sky(){
 vec3 c=texture(panorama,SKY_COORDS).rgb;
 float above=smoothstep(-.14,.11,EYEDIR.y);
 c=mix(horizon.rgb*(.82+.18*smoothstep(-.8,0.0,EYEDIR.y)),c,above);
 if(AT_CUBEMAP_PASS){float m=max(max(c.r,c.g),c.b);c*=min(1.0,2.8/max(m,.001));}
 COLOR=min(c,vec3(40.0));
}
