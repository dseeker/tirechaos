shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// The blades are actual tapered geometry, not transparent cutout cards.
// A scan-derived, edge-padded atlas allows true mipmapping and anisotropy.
uniform sampler2D blade_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D blade_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind_clock=0.0;
uniform vec3 tire_position=vec3(-999.0);
uniform float tire_motion=0.0;
uniform float wind_strength=1.0;
varying float blade_height;
void vertex(){
    blade_height=UV2.y;
    vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    float wind=0.64*sin(wp.x*.22+wp.z*.16-wind_clock*1.35)
              +0.26*sin(wp.x*.8-wp.z*.28-wind_clock*2.15)
              +0.10*sin(wind_clock*3.1+wp.z*.9);
    vec3 displacement=vec3(.034,0.0,.061)*wind*wind_strength;
    vec2 away=wp.xz-tire_position.xz;
    float d=length(away);
    float push=(1.0-smoothstep(.12,1.25,d))*tire_motion*(1.0-smoothstep(.5,1.3,abs(wp.y-tire_position.y)));
    displacement+=vec3(away.x,0.0,away.y)*push*.6;
    displacement.y-=push*.14;
    VERTEX+=(inverse(mat3(MODEL_MATRIX))*displacement)*blade_height*blade_height;
    // Continuous geometry LOD: flatten to ground before conservative cell
    // culling instead of temporal dither/alpha fading which sparkles in motion.
    float fade=1.0-smoothstep(23.0,39.0,length(wp-CAMERA_POSITION_WORLD));
    VERTEX.y=(VERTEX.y+.025)*fade-.025;
}
void fragment(){
    // The source UV rectangle remains identical to the web mesh; remap into
    // the padded desktop scan crop rather than sampling black atlas padding.
    vec2 uv=clamp((UV-vec2(.51,.918))/vec2(.28,.053),vec2(.002),vec2(.998));
    vec3 tex=texture(blade_albedo,uv).rgb;
    ALBEDO=tex*COLOR.rgb*mix(.72,1.04,smoothstep(0.0,.82,blade_height))*vec3(.99,1.0,.96);
    NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz,.58));
    NORMAL_MAP=texture(blade_normal,uv).rgb;
    NORMAL_MAP_DEPTH=.18;
    ROUGHNESS=.89;
    SPECULAR=.20;
    AO=mix(.66,1.0,smoothstep(0.0,.68,blade_height));
    BACKLIGHT=ALBEDO*vec3(.20,.29,.12)*blade_height;
}
