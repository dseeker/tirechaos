uniform bool regional_road_enabled=false;
uniform sampler2D regional_road_roles:repeat_disable,filter_linear_mipmap;
uniform sampler2D regional_hard_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D regional_hard_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D regional_hard_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D regional_natural_albedo:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D regional_natural_normal:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D regional_natural_roughness:repeat_enable,filter_linear_mipmap_anisotropic;
// The same official vector-derived role mask partitions existing real
// terrain collider triangles. No floating strip or baked photo brightness.
void swiss_regional_road_apply(vec3 p,vec3 world_normal,float far_m,inout vec3 base,inout vec3 normal_world,inout float rough,inout float spec,inout float ao) {
 if(!regional_road_enabled || any(lessThan(p.xz,vec2(3360.,320.))) || any(greaterThanEqual(p.xz,vec2(4480.,1440.))))return;
 vec2 role=texture(regional_road_roles,(p.xz-vec2(3360.,320.))/1120.).rg;
 float w=clamp(role.x+role.y,0.,1.);if(w<.001)return;
 vec2 weights=role/max(.001,role.x+role.y);
 vec2 a=p.xz/3.0;vec2 g=p.xz/2.5;
 vec3 col=texture(regional_hard_albedo,a).rgb*weights.x+texture(regional_natural_albedo,g).rgb*weights.y;
 vec2 bump=(texture(regional_hard_normal,a).xy*weights.x+texture(regional_natural_normal,g).xy*weights.y)*2.-1.;
 vec3 tangent=vec3(bump.x,0.,bump.y);tangent-=world_normal*dot(tangent,world_normal);
 vec3 road_n=normalize(world_normal+tangent*.55*(1.-far_m));
 float road_rough=texture(regional_hard_roughness,a).r*weights.x+texture(regional_natural_roughness,g).r*weights.y;
 base=mix(base,col,w);
 normal_world=normalize(mix(normal_world,road_n,w));
 rough=mix(rough,clamp(road_rough,.56,.99),w);
 spec=mix(spec,.20,w);
 ao=mix(ao,1.,w);
}
