shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform sampler2D scene_color:hint_screen_texture,filter_linear;
uniform float strength=.5;
void vertex(){
 float sx=length(MODEL_MATRIX[0].xyz),sy=length(MODEL_MATRIX[1].xyz);
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*sx,0.0),vec4(INV_VIEW_MATRIX[1].xyz*sy,0.0),vec4(INV_VIEW_MATRIX[2].xyz,0.0),MODEL_MATRIX[3]);
}
void fragment(){
 vec2 p=UV*2.0-1.0;
 float fade=(1.0-smoothstep(.30,1.0,length(p)))*strength;
 vec2 offs=vec2(sin(p.y*27.0+TIME*4.0+sin(p.x*8.0)),cos(p.x*21.0-TIME*3.0))*fade*.005;
 ALBEDO=texture(scene_color,clamp(SCREEN_UV+offs,vec2(.001),vec2(.999))).rgb;
 ALPHA=fade*.78;
}
