shader_type spatial;
render_mode diffuse_burley, cull_disabled;
uniform vec4 plumage : source_color=vec4(0.22,0.23,0.25,1.0);
uniform vec4 trim_color : source_color=vec4(0.09,0.07,0.06,1.0);
void fragment(){
    vec2 p=UV*vec2(31.0,16.0);
    float row=floor(p.y);
    p.x+=mod(row,2.0)*0.5;
    float barbs=0.5+0.5*sin(p.x*45.0+abs(fract(p.y)-0.5)*15.0);
    float edge=smoothstep(0.34,0.50,abs(fract(p.x)-0.5));
    ALBEDO=mix(plumage.rgb,trim_color.rgb,edge*0.32)*mix(0.8,1.14,barbs)*COLOR.rgb;
    ROUGHNESS=0.86;
    SPECULAR=0.22;
}
