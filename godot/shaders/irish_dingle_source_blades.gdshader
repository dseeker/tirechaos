shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
uniform sampler2D source_rgba : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D source_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D source_rough : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D source_scattering : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
void fragment() {
 vec4 original = texture(source_rgba, UV);
 ALBEDO = original.rgb;
 ALPHA = original.a;
 ALPHA_SCISSOR_THRESHOLD = 0.43;
 NORMAL_MAP = texture(source_normal, UV).rgb;
 NORMAL_MAP_DEPTH = 0.65;
 ROUGHNESS = texture(source_rough, UV).r;
 // Actual Foliage008 transmitted-light photo, not added emissive fill.
 BACKLIGHT = texture(source_scattering, UV).rgb * 0.35;
}
