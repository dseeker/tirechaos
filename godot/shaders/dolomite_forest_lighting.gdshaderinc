// Shared material-local forest illumination. Texture samples are authored
// sRGB; Forward+ supplies linear samples, Compatibility supplies sRGB.
// Keep source texture hue and detail, gently lift crushed leaf albedo, and
// approximate diffuse reflection + two-sided needle transmission. Real
// directional attenuation/shadows are kept; this is not an unshaded forest.
vec3 forest_linear(vec3 c, bool srgb) {
	return srgb ? pow(max(c, vec3(0.0)), vec3(2.2)) : c;
}
vec3 forest_target(vec3 c, bool srgb) {
	return srgb ? pow(max(c, vec3(0.0)), vec3(1.0 / 2.2)) : c;
}
vec3 forest_reflectance(vec3 source, vec3 tint, bool srgb) {
	vec3 base = forest_linear(source, srgb);
	// Conifer source needle RGB is unusually dark (~32,54,30 sRGB);
	// bounded calibration raises recoverable midtones rather than painting
	// constant green. Reddish branch details keep relative source variation.
	vec3 corrected = pow(max(base,vec3(0.0001)),vec3(0.82));
	// Native matched screenshots showed the first calibration was too
	// luminous and saturated. Keep more of the dark natural source, neutral
	// green source variation, and avoid bright foliage plastic.
	float lum=dot(corrected,vec3(.2126,.7152,.0722));
	corrected=mix(corrected,vec3(lum),.16);
	return clamp(corrected * mix(vec3(1.),tint,0.76) * vec3(.99,1.,.96)*.88,vec3(0.),vec3(0.54));
}
vec3 forest_scatter(float ndotl,float forward_scatter) {
	// Broad, two-sided directional response; smaller warm-green
	// transmission component from back-facing illuminated needles.
	float wrapped = clamp((ndotl+0.25)/1.25,0.,1.);
	// The first symmetric |N·L| made back-facing needles as bright as
	// sunlit crowns. Preserve actual shaded-side directional separation;
	// back faces receive only a modest two-sided/transmitted component.
	float diffuse = 0.55*max(ndotl,0.)+0.18*wrapped+0.12*abs(ndotl);
	float trans = 0.12*max(-ndotl,0.)+0.035*forward_scatter;
	return vec3(diffuse) + vec3(0.80,1.00,0.53)*trans;
}
