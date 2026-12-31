shader_type canvas_item;
render_mode unshaded;
uniform sampler2D samples:filter_nearest,repeat_disable;
uniform bool distant_backdrop=false;
vec2 terrain_uv(vec2 p,float scale,float angle){return p;}
mat2 cover_rotation(float angle){return mat2(vec2(1.,0.),vec2(0.,1.));}
#include "res://tests/irish_wetbed_legacy_reference.gdshaderinc"
void fragment(){
 vec4 sample_point=texture(samples,UV);
 float w=wetbed_weight(sample_point.xyz);
 COLOR=vec4(w>0.?1.:0.,w,0.,1.);
}
