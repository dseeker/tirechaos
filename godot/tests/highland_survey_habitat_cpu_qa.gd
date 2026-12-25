extends SceneTree
# CPU-only Godot material/source proof. No game world allocation or GPU claim.
const Art=preload("res://scripts/highland_survey_art.gd")
const Field=preload("res://scripts/highland_survey_field.gd")
class Profile extends RefCounted:
 var field=Field.new()
 func surveyed_apron_bounds()->Rect2:return field.bounds()
 func highland_survey_snapshot()->Dictionary:return field.snapshot()
func _initialize()->void:
 var p=Profile.new()
 if not p.field.initialize():push_error("source "+p.field.status);quit(1);return
 var a=Art.new()
 if not a.configure(p):push_error("art "+a.status);quit(2);return
 var count:=0;var means:=Vector4.ZERO;var roles:=Vector3.ZERO
 var bounds:Rect2=p.field.bounds()
 for x in 41:
  for z in 41:
   var at:=bounds.position+bounds.size*Vector2(float(x)/40.,float(z)/40.)
   var w:=a.sample("habitat_weights",at);var plant:=a.sample("plant_likelihood",at)
   if absf(w.r+w.g+w.b+w.a-1.)>.015:push_error("invalid normalized source habitat");quit(3);return
   means+=Vector4(w.r,w.g,w.b,w.a)
   roles+=Vector3(1 if plant.r>.30 else 0,1 if plant.g>.30 else 0,1 if plant.b>.30 else 0)
   count+=1
 for web in [true,false]:
  var m=a.material(web)
  if m==null:push_error("material "+a.status);quit(4);return
  for k in a.textures:
   if m.get_shader_parameter(k)==null:push_error("missing mask "+k);quit(5);return
  for k in ["grass","heath","sparse","wet","mossy","dark_rock","scree"]:
   var tex:Texture2D=m.get_shader_parameter(k+"_color")
   if tex==null or tex.get_width()<512 or not tex.get_image().has_mipmaps():push_error("missing photographic scan "+k);quit(6);return
  if not web:
   for k in ["grass","heath","wet","mossy","scree"]:
    var n:Texture2D=m.get_shader_parameter(k+"_normal");var orm:Texture2D=m.get_shader_parameter(k+"_orm")
    if n==null or orm==null or not n.get_image().has_mipmaps() or not orm.get_image().has_mipmaps():push_error("missing mipmapped desktop physical source "+k);quit(7);return
 print("HIGHLAND SURVEY ACTUAL MASKS / SHADER SOURCE BINDINGS PASS ",JSON.stringify({"status":a.status,"map_size":str(a.size),"sample_count":count,"mean_normalized_weights":str(means/float(count)),"cells_heather_grass_scree":str(roles),"source_hash":p.field.manifest.original_float32_le_sha256}))
 quit()
