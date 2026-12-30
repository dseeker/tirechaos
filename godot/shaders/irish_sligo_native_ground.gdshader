shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Exact categorical source sampling; texture recipes, not actual ortho imagery.
// The four PBR scans are existing credited CC0 physical materials.
uniform sampler2D classes : filter_nearest, repeat_disable;
uniform vec4 class_weights[23];
uniform vec4 class_tints[23];
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
int category(vec2 uv) { return clamp(int(round(texture(classes,uv).r*255.0)),1,22); }
void fragment() {
	vec2 pixel = 1.0 / vec2(2241.0,4641.0);
	int c = category(UV2);
	int n = category(UV2 + vec2(0,-pixel.y));
	int s = category(UV2 + vec2(0,pixel.y));
	int e = category(UV2 + vec2(pixel.x,0));
	int w = category(UV2 - vec2(pixel.x,0));
	// Narrow visual blend; source categorical atlas stays exact, this does
	// not invent geometry or mix physical surface classes.
	vec4 mixw = .68*class_weights[c]+.08*(class_weights[n]+class_weights[s]+class_weights[e]+class_weights[w]);
	vec3 tint = (.68*class_tints[c]+.08*(class_tints[n]+class_tints[s]+class_tints[e]+class_tints[w])).rgb;
	vec2 metres = UV * 3.2;
	vec2 g = metres / 2.0;
	vec2 d = metres / 2.0;
	vec2 r = metres / 2.0;
	vec2 p = metres;
	ALBEDO = (texture(grass_albedo,g).rgb*mixw.x + texture(soil_albedo,d).rgb*mixw.y + texture(rock_albedo,r).rgb*mixw.z + texture(gravel_albedo,p).rgb*mixw.w)*tint;
	vec3 normal = (texture(grass_normal,g).rgb*mixw.x + texture(soil_normal,d).rgb*mixw.y + texture(rock_normal,r).rgb*mixw.z + texture(gravel_normal,p).rgb*mixw.w)*2.0-1.0;
	NORMAL_MAP = normalize(normal)*.5+.5;
	ROUGHNESS = texture(grass_roughness,g).r*mixw.x + texture(soil_roughness,d).r*mixw.y + texture(rock_roughness,r).r*mixw.z + texture(gravel_roughness,p).r*mixw.w;
	METALLIC = 0.0;
}
