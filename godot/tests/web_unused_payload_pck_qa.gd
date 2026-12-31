extends SceneTree
# Actual exported PCK mounted into a clean independent Godot project.
# Verify absent resources, surviving real runtime resources and sizes.
func _initialize()->void:
 var args:=OS.get_cmdline_user_args()
 if args.size()!=1 or not ProjectSettings.load_resource_pack(args[0]):
  push_error("failed to mount actual exported PCK");quit(2);return
 var absent:=["res://assets/skies/kloppenheim_05_puresky.hdr","res://assets/skies/rustig_koppie_puresky.hdr"]
 for model in ["enamel-tin-cup","football","green-plastic-watering-can","takeaway-coffee-cup"]:
  for lod in [1,2]:absent.append("res://assets/models/irish_starter_source_props/%s/%s_lod%d.glb"%[model,model,lod])
 var intact:=["res://assets/skies/sunflowers_puresky.hdr","res://assets/skies/snow_field_2_puresky.hdr","res://assets/skies/snow_field_puresky.hdr","res://assets/skies/kloppenheim_03_puresky.hdr","res://assets/skies/table_mountain_1_puresky.hdr","res://assets/skies/kloofendal_43d_clear_puresky.hdr","res://assets/skies/kloofendal_48d_partly_cloudy_puresky.hdr","res://assets/terrain/highland_survey/wet_mud_albedo.jpg","res://assets/terrain/highland_survey/wet_mud_normal.jpg","res://assets/terrain/highland_survey/wet_mud_orm.jpg","res://assets/irish_meadow_material/grass001_albedo.jpg"]
 var result:Dictionary={"absent":[],"intact":[],"other_resources":[]}
 var good:=true
 for path:String in absent:
  var exists:=ResourceLoader.exists(path)
  result.absent.append({"path":path,"exists":exists});good=good and not exists
 for path:String in intact:
  var t:=load(path) as Texture2D
  var size:=Vector2i(t.get_size()) if t!=null else Vector2i.ZERO
  var ok:bool=t!=null and size.x>0 and size.y>0 and (not "wet_mud_" in path or size==Vector2i(2048,2048))
  result.intact.append({"path":path,"size":[size.x,size.y],"ok":ok});good=good and ok
 for path:String in ["res://assets/models/dairy-cow.glb","res://assets/models/alpine_fir.glb","res://assets/models/mature_spruce/alpine_spruce_lod1.glb","res://shaders/irish_meadow_brook_optical.gdshader","res://shaders/irish_meadow_pond_optical_web.gdshader"]:
  var exists:=ResourceLoader.exists(path);result.other_resources.append({"path":path,"exists":exists});good=good and exists
 print("ACTUAL PACK RESOURCE RECEIPT ",JSON.stringify(result));quit(0 if good else 1)
