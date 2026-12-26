extends SceneTree
# Actual licensed imported source meshes, without allocating a terrain world.
const Ecology=preload("res://scripts/highland_survey_ecology.gd")
func _initialize()->void:
 var e:=Ecology.new();e.low=true
 if not e._load_survey_assets():push_error("actual survey ecology source import failed");e.free();quit(1);return
 var model_info:Array=[]
 var alpha_count:=0;var good:=true
 for d in e.models:
  var near:Mesh=d.near;var far:Mesh=d.far
  var b:=near.get_aabb();var f:=far.get_aabb()
  good=good and absf(b.position.y)<.002 and absf(f.position.y)<.002 and b.size.y>.01 and f.size.y>.01 and int(d.near_tris)>0 and int(d.far_tris)>0 and b.size.distance_to(f.size)<.002
  if d.kind!="microclast":
   var mat:=near.surface_get_material(0) as ShaderMaterial
   var tex:Texture2D=mat.get_shader_parameter("plant_color") if mat!=null else null
   if tex!=null:
    var im:=tex.get_image()
    if im.is_compressed():im.decompress()
    var low_alpha:=1.;var high_alpha:=0.
    for x in range(0,im.get_width(),maxi(1,im.get_width()/64)):
     for y in range(0,im.get_height(),maxi(1,im.get_height()/64)):
      var a:=im.get_pixel(x,y).a;low_alpha=minf(low_alpha,a);high_alpha=maxf(high_alpha,a)
    alpha_count+=int(low_alpha<.2 and high_alpha>.8)
  model_info.append({"kind":d.kind,"near_triangles":d.near_tris,"far_triangles":d.far_tris,"near_size":str(b.size),"far_size":str(f.size),"roots_y":[b.position.y,f.position.y]})
 print("ACTUAL HIGHLAND ECOLOGY SOURCE MODELS ",JSON.stringify({"models":model_info,"source_alpha_count":alpha_count,"rooted_and_finite":good}))
 var rc:=0 if e.models.size()==7 and alpha_count==6 and good else 2
 print(("PASS " if rc==0 else "FAIL ")+"all seven real sourced rooted near/far models and six alpha-bearing foliage meshes")
 e.free();quit(rc)
