shader_type sky;
// Only photographic source sampling and separation of the measured direct solar disk.
// No added haze gradient, artistic color filter, procedural clouds, or geometry illusion.
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform float source_rotation_turns = 0.0;
uniform vec3 source_sun_direction = vec3(-0.57, 0.20, 0.80);
uniform vec3 disk_adjacent_reference = vec3(38.75,25.25,10.375);
vec2 source_uv(vec3 d) {
	return vec2(fract(atan(d.x,-d.z)/TAU+source_rotation_turns), acos(clamp(d.y,-1.0,1.0))/PI);
}
void sky() {
	vec3 d=normalize(EYEDIR);
	vec2 uv=source_uv(d);
	vec3 rgb=texture(panorama,uv).rgb;
	if (AT_CUBEMAP_PASS) {
		rgb=textureLod(panorama,uv,0.0).rgb;
		// Remove the measured direct solar lobe (and the sky-only mirrored lower
		// hemisphere's duplicate lobe) from IBL. The real DirectionalLight
		// supplies it instead; the actual background still uses untouched HDR.
		vec3 sd=normalize(source_sun_direction);
		float a=abs(d.y);
		vec3 toward=vec3(d.x,a,d.z);
		float lobe=smoothstep(cos(radians(1.5)),cos(radians(1.0)),dot(toward,sd));
		rgb=mix(rgb,disk_adjacent_reference,lobe);
	}
	COLOR=rgb;
}
