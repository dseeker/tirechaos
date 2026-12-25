shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.67,0.58,0.43,0.45);
void vertex(){
 vec3 scale=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*scale.x,0.0),vec4(INV_VIEW_MATRIX[1].xyz*scale.y,0.0),vec4(INV_VIEW_MATRIX[2].xyz*scale.z,0.0),MODEL_MATRIX[3]);
}
void fragment(){
 vec2 d=UV*2.0-1.0;
 float r=dot(d,d);
 float soft=pow(max(0.0,1.0-r),2.1);
 ALBEDO=tint.rgb;
 ALPHA=soft*tint.a*COLOR.a;
}
