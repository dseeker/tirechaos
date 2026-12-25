shader_type spatial;
render_mode diffuse_lambert,specular_disabled;
#include "res://shaders/highland_survey_habitat_common.gdshaderinc"
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 float dist=length(VERTEX);vec4 w=survey_weights(world_p);
 vec3 n=survey_normal(world_p,world_n,dist);
 ALBEDO=survey_color(world_p,n,w,dist,true);
 NORMAL=normalize(mat3(VIEW_MATRIX)*n);
 ROUGHNESS=dot(w,vec4(.85,.90,.76,.87));SPECULAR=.15;
}
