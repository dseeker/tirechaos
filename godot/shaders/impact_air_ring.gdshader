shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform bool ring = true;
uniform float opacity : hint_range(0.0,1.0) = 0.24;
uniform vec4 tint : source_color = vec4(0.64,0.50,0.35,1.0);
uniform float phase : hint_range(0.0,1.0) = 0.0;
float hash2(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise2(vec2 p) {
 vec2 cell=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash2(cell),hash2(cell+vec2(1.0,0.0)),f.x),mix(hash2(cell+vec2(0.0,1.0)),hash2(cell+vec2(1.0,1.0)),f.x),f.y);
}
void vertex() {
 if (!ring) {
  vec3 axes=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
  MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*axes.x,0.0),vec4(INV_VIEW_MATRIX[1].xyz*axes.y,0.0),vec4(INV_VIEW_MATRIX[2].xyz*axes.z,0.0),MODEL_MATRIX[3]);
 }
}
void fragment() {
 vec2 xy=UV*2.0-1.0;
 float r=length(xy);
 float shape;
 if (ring) {
  // Broken, expanding dust gust rather than a luminous perfect circle.
  // Stable angular eddies, soft trailing skirt and a fast fade.
  vec2 dir=xy/max(r,0.001);
  float eddy=noise2(dir*5.7+vec2(phase*0.9,-phase*0.6));
  float fine=noise2(xy*13.0+dir*phase*2.0);
  float q=r+(eddy-0.5)*0.13;
  float front=smoothstep(0.38,0.67,q)*(1.0-smoothstep(0.73,1.0,q));
  float skirt=smoothstep(0.18,0.48,q)*(1.0-smoothstep(0.55,0.86,q));
  shape=(front*0.76+skirt*0.24)*mix(0.21,0.86,eddy)*mix(0.58,1.0,fine);
 } else {
  shape=pow(max(0.0,1.0-abs(xy.x)),1.6)*(1.0-smoothstep(0.0,1.0,abs(xy.y)));
 }
 ALBEDO=tint.rgb;
 ALPHA=clamp(shape*opacity*COLOR.a,0.0,1.0);
}
