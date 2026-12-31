shader_type canvas_item;
render_mode unshaded;
uniform sampler2D samples:filter_nearest,repeat_disable;
uniform bool distant_backdrop=false;
uniform sampler2D landcover_weights:filter_linear,repeat_disable;
uniform vec2 irish_atlas_size=vec2(1.);
vec2 terrain_uv(vec2 p,float scale,float angle){return p;}
mat2 cover_rotation(float angle){return mat2(vec2(1.,0.),vec2(0.,1.));}
#include "res://shaders/irish_meadow_wetbed.gdshaderinc"
#include "res://shaders/irish_meadow_bank_surface.gdshaderinc"
void fragment(){
 vec4 sample_point=texture(samples,UV);
 float wet=wetbed_weight(sample_point.xyz);
 float near_bank=wetbank_surface_weight(sample_point.xyz,wet,0.);
 float far_bank=wetbank_surface_weight(sample_point.xyz,wet,180.);
 COLOR=vec4(wet>0.?1.:0.,near_bank,far_bank,1.);
}
