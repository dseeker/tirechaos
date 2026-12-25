extends SceneTree
# Actual production stage, three matched render variants from same physical geometry.
var g:Node3D
var output:=""
var view_filter:="02-north-west-summit"
var original_material:ShaderMaterial
var original_far:ShaderMaterial
var actual_materials:Dictionary={}
var w:MountainWorld
func _initialize()->void:call_deferred("run")
func variant(mode:int)->void:
 for mi in actual_materials:
  if not is_instance_valid(mi) or mi.is_queued_for_deletion():continue
  if mode==0:mi.material_override=original_far if str(mi.name).begins_with("ScenicApron_") else original_material
  else:mi.material_override=actual_materials[mi]
 w.highland_survey_ecology.visible=mode>0
 w.highland_survey_exterior.visible=mode>1
 var bounds:Rect2=w.regional_profile.call("surveyed_apron_bounds")
 g.camera.far=15000. if mode>1 else bounds.size.length()+200.
func snap(name:String,eye:Vector3,look:Vector3,fov:float)->void:
 if view_filter!="all" and view_filter!=name:return
 g.camera.global_position=eye;g.camera.look_at(look);g.camera.fov=fov
 w.sync_region(eye,Vector3.ZERO);w.highland_survey_ecology.sync(eye,true);await physics_frame
 await process_frame;await process_frame
 # The actual fine/coarse meshes may have switched after movement.
 actual_materials.clear()
 for mi in w.regional_stream.find_children("*","MeshInstance3D",true,false):
  if mi.is_queued_for_deletion():continue
  var current:=mi.material_override as ShaderMaterial
  if current!=null and current.shader==w.ground_material.shader:actual_materials[mi]=current
 for mode in 3:
  variant(mode)
  RenderingServer.render_loop_enabled=true
  for i in 3:await process_frame;await RenderingServer.frame_post_draw
  var prefix:String=["baseline","habitat","habitat-exterior"][mode]
  var path:=output.path_join(prefix+"-"+name+".png")
  print("HIGHLAND SURVEY HABITAT NATIVE ",prefix," ",name," save=",root.get_texture().get_image().save_png(path)," eye=",eye," look=",look," FOV=",fov," meshes=",actual_materials.size()," ecology=",w.highland_survey_ecology.snapshot().instances," habitat_visible=",w.highland_survey_ecology.visible," exterior_visible=",w.highland_survey_exterior.visible," camera_far=",g.camera.far," renderer=",RenderingServer.get_current_rendering_method())
  RenderingServer.render_loop_enabled=false
func run()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
  if a.begins_with("--capture-view="):view_filter=a.trim_prefix("--capture-view=")
 if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
 DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
 g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
 for i in 4:await physics_frame
 g.career.progress.clean_stars[0]=2;g.career.progress.clean_scores[0]=1265
 if not g._career_set_stage(1,CareerProgress.Mode.CAREER):quit(3);return
 for i in 4:await physics_frame
 w=g.world;var p:RegionalTerrainScale=w.regional_profile
 if p==null or not p.has_method("highland_survey_snapshot") or w.highland_survey_art==null or w.highland_survey_ecology==null or w.highland_survey_exterior==null:quit(4);return
 original_material=w.regional_landcover_art.material(WebProfile.compatibility())
 original_far=original_material.duplicate() as ShaderMaterial;original_far.set_shader_parameter("distant_backdrop",true)
 g.set_process(false);g.set_physics_process(false);g.camera.set_process(false);g.camera.set_physics_process(false)
 var tire:Vector3=g.tire.global_position
 await snap("01-ready",g.camera.global_position,g.camera.global_position-g.camera.global_basis.z*10.,g.camera.fov)
 for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
 await snap("02-north-west-summit",tire+Vector3(-8,24,12),Vector3(-225,p.height(-225,-720)+5.,-720),62.)
 for row in [[0,850.,"03-north-valley",14.],[2,650.,"04-east-cliff",24.],[7,1050.,"05-northwest-glen",24.],[0,850.,"06-north-valley-ground",2.5]]:
  var a:float=TAU*int(row[0])/8.;var q:Vector2=p.call("radial_site",a,float(row[1]));var l:Vector2=p.call("radial_site",a,float(row[1])+(12. if int(row.size())>3 and float(row[3])<3. else 95.))
  var eye:=Vector3(q.x,w.surface_fx_height(q.x,q.y)+float(row[3]),q.y);var look:=Vector3(l.x,p.height(l.x,l.y)+(1. if float(row[3])<3. else 5.),l.y)
  await snap(row[2],eye,look,64.)
 quit()
