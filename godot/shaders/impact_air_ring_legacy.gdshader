shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform bool ring = true;
uniform float opacity : hint_range(0.0,1.0) = 0.6;
void vertex() {
 if (!ring) {
  vec3 axes=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
  MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*axes.x,0.0),vec4(INV_VIEW_MATRIX[1].xyz*axes.y,0.0),vec4(INV_VIEW_MATRIX[2].xyz*axes.z,0.0),MODEL_MATRIX[3]);
 }
}
void fragment() {
 vec2 xy=UV*2.0-1.0;
 float r=length(xy);
 float shape=ring ? smoothstep(0.63,0.77,r)*(1.0-smoothstep(0.79,0.97,r)) : pow(max(0.0,1.0-abs(xy.x)),1.6)*(1.0-smoothstep(0.0,1.0,abs(xy.y)));
 ALBEDO=vec3(0.94,0.89,0.76);
 ALPHA=shape*opacity*COLOR.a;
}
