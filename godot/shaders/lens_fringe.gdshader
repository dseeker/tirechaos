shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength : hint_range(0.0,0.004)=0.0;
void fragment() {
	vec2 uv=SCREEN_UV;
	// Chromatic displacement grows toward the frame corners, with almost
	// exactly zero at the subject-centered region; not a full-image RGB split.
	vec2 radial=uv-vec2(.5);
	float rr=dot(radial,radial)*2.0;
	vec2 offset=radial*rr*strength;
	vec2 lo=vec2(.001), hi=vec2(.999);
	vec3 mid=textureLod(scene_color,uv,0.0).rgb;
	float red=textureLod(scene_color,clamp(uv+offset,lo,hi),0.0).r;
	float blue=textureLod(scene_color,clamp(uv-offset,lo,hi),0.0).b;
	COLOR=vec4(red,mid.g,blue,1.0);
}
