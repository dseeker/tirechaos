shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_burley;
// Original authored per-tire height atlas (R = molded high tread).
uniform sampler2D tread_atlas : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec4 impression;
void vertex(){ impression=COLOR; }
void fragment(){
	float pressure=clamp(impression.g,0.0,1.0);
	float width_ratio=clamp(impression.b,0.0,1.0);
	float across=clamp((UV.x-.5)*width_ratio+.5,0.0,1.0);
	float row=round(clamp(impression.r,0.0,1.0)*14.0);
	vec2 tread_uv=vec2(fract(UV.y),(row*256.0+8.0+across*239.0+.5)/3840.0);
	vec4 tread=texture(tread_atlas,tread_uv);
	float pressed=smoothstep(.35,.82,tread.r);
	float edge=1.0-smoothstep(.76,1.0,abs(UV.x*2.0-1.0));
	vec2 dirt_uv=vec2((UV.x-.5)*UV2.y*width_ratio,UV2.x)/2.0;
	vec3 soil=texture(soil_color,dirt_uv).rgb;
	// Darken and compact only the raised rubber contact pattern. No fake
	// wet specular or exaggerated black tube stripe.
	ALBEDO=soil*(1.0-(.10+.32*pressure)*pressed);
	ROUGHNESS=mix(texture(soil_roughness,dirt_uv).r,.89,pressure*pressed*.55);
	vec2 grain=texture(soil_normal,dirt_uv).rg*2.0-1.0;
	// Authored tread normal direction inverted for an impression. This
	// is shallow shading, never collision or terrain displacement.
	vec2 relief=-(tread.ba*2.0-1.0)*pressure*.18;
	vec2 normal_xy=clamp(grain*.65+relief,vec2(-.65),vec2(.65));
	NORMAL_MAP=vec3(normal_xy,sqrt(max(.01,1.0-dot(normal_xy,normal_xy))))*.5+.5;
	ALPHA=edge*impression.a*(.32+.68*pressed);
}
