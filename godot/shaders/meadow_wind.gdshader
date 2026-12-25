shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D blade_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D blade_alpha : filter_linear_mipmap_anisotropic;
uniform sampler2D blade_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform float wind_clock=0.0;
uniform vec3 tire_position=vec3(-999.0);
uniform float tire_motion=0.0;
uniform float wind_strength=1.0;
varying float blade_height;
void vertex() {
    blade_height=UV2.y;
    vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    float wind=0.55*sin(wp.x*0.27+wp.z*0.18-wind_clock*1.9)
              +0.27*sin(wp.x*0.9-wp.z*0.37-wind_clock*3.1)
              +0.18*sin(wind_clock*5.4+wp.z*1.8);
    vec3 displacement=vec3(0.055,0.0,0.10)*wind*wind_strength;
    vec2 away=wp.xz-tire_position.xz;
    float d=length(away);
    float push=(1.0-smoothstep(0.12,1.25,d))*tire_motion*(1.0-smoothstep(0.5,1.3,abs(wp.y-tire_position.y)));
    displacement+=vec3(away.x,0.0,away.y)*push*0.6;
    displacement.y-=push*0.14;
    VERTEX+=(inverse(mat3(MODEL_MATRIX))*displacement)*blade_height*blade_height;
}
void fragment() {
    vec3 tex=texture(blade_albedo,UV).rgb;
    // Real leaf color retains its fine grain. Slight up-normal removes the
    // unnaturally dark edge-on ribbon normals; transmitted light is green.
    tex=max(tex,vec3(0.065,0.085,0.023));
    ALBEDO=tex*COLOR.rgb*mix(0.88,1.16,blade_height)*vec3(0.97,1.14,0.80);
    NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz,0.82));
    ROUGHNESS=0.86;
    SPECULAR=0.28;
    BACKLIGHT=ALBEDO*vec3(0.42,0.58,0.23)*blade_height;
}
