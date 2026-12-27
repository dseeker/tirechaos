shader_type spatial;
render_mode cull_disabled,blend_mix,depth_draw_never,shadows_disabled;
// CPU particle shader: INSTANCE_CUSTOM is Godot's particle angle/age data,
// not a handmade MultiMesh velocity vector. Preserve particle-world origin,
// visual size and rotation; use a camera-facing 2-triangle source alpha sprite.
uniform sampler2D chip_atlas:source_color,repeat_disable,filter_linear_mipmap;
uniform sampler2D depth_tex:hint_depth_texture,repeat_disable,filter_nearest;
uniform int atlas_row=0;
uniform vec4 material_tint:source_color=vec4(1.);
uniform float sprite_opacity=1.;
varying vec4 tint;
varying flat float phase;
varying flat float variant;
void vertex(){
 tint=COLOR;
 phase=clamp(INSTANCE_CUSTOM.w>.001?INSTANCE_CUSTOM.y/INSTANCE_CUSTOM.w:INSTANCE_CUSTOM.y,0.,1.);
 variant=float(INSTANCE_ID%4);
 vec3 dim=vec3(length(MODELVIEW_MATRIX[0].xyz),length(MODELVIEW_MATRIX[1].xyz),length(MODELVIEW_MATRIX[2].xyz));
 float r=INSTANCE_CUSTOM.x;vec2 x=vec2(cos(r),sin(r));vec2 y=vec2(-x.y,x.x);
 vec4 origin=MODELVIEW_MATRIX[3];
 MODELVIEW_MATRIX=mat4(vec4(x*dim.x,0.,0.),vec4(y*dim.y,0.,0.),vec4(0.,0.,dim.z,0.),origin);
}
void fragment(){
 vec2 uv=(vec2(variant,float(atlas_row))+clamp(UV,vec2(.5/96.),vec2(95.5/96.)))/vec2(4.,6.);
 vec4 src=texture(chip_atlas,uv);
 float a=pow(src.a,.84)*tint.a*material_tint.a*sprite_opacity*(1.-smoothstep(.72,1.,phase));
 // Softly terminate sub-pixel near-ground fragments into actual depth;
 // no screen copy, no artificial foreground blocks.
 float z=texture(depth_tex,SCREEN_UV).x;
 vec4 behind=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
 float gap=VERTEX.z-behind.z/max(.000001,behind.w);
 a*=smoothstep(0.,.025,gap)*smoothstep(.045,.15,-VERTEX.z);
 if(a<.006){discard;}
 ALBEDO=src.rgb*material_tint.rgb*tint.rgb;ALPHA=a;
 METALLIC=atlas_row==1?.25:0.;ROUGHNESS=atlas_row==1?.52:.87;SPECULAR=atlas_row==1?.55:.18;
 if(atlas_row==5){EMISSION=src.rgb*material_tint.rgb*tint.rgb*1.25;ROUGHNESS=1.;}
}
