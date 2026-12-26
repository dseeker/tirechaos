shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
// World-ground-conforming triangle fan, not a screen-space/shadow-map sample.
// Smooth analytic footprint deliberately independent of camera or map texels.
uniform float strength : hint_range(0.0,0.65)=0.36;
void fragment(){
 float r=length(UV*2.0-1.0);
 ALBEDO=vec3(.035,.045,.055);
 ALPHA=strength*(1.0-smoothstep(.22,1.0,r));
}
