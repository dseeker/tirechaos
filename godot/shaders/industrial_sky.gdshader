shader_type sky;
// Preserve the photographed upper hemisphere and measured sun. A pure-sky
// panorama's stretched lower pixels are not an industrial ground reflection.
uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform float diffuse_ceiling=2.8;
void sky(){
 vec3 photo=texture(panorama,SKY_COORDS).rgb;
 vec3 neutral=vec3(.30,.34,.36);
 vec3 c=mix(neutral,photo,smoothstep(-.075,.035,EYEDIR.y));
 if(AT_CUBEMAP_PASS){float m=max(max(c.r,c.g),c.b);c*=min(1.0,diffuse_ceiling/max(m,.001));}
 COLOR=min(c,vec3(40.0));
}
