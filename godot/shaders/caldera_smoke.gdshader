shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
varying vec4 tint;
void vertex(){
    // Camera-facing pooled world particles, with per-particle size and fade.
    float s=length(MODEL_MATRIX[0].xyz);
    MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*s,0.0),vec4(INV_VIEW_MATRIX[1].xyz*s,0.0),vec4(INV_VIEW_MATRIX[2].xyz*s,0.0),MODEL_MATRIX[3]);
    tint=COLOR;
}
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){
 vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void fragment(){
 vec2 p=UV*2.0-1.0; float n=noise(p*3.4+vec2(TIME*.16,-TIME*.38));
 float puff=1.0-smoothstep(.35,.99,length(p)+.22*(n-.5));
 ALBEDO=tint.rgb*(.65+.65*n);
 ALPHA=tint.a*puff*(.52+.48*n);
}
