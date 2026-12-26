extends SceneTree
# Diagnostic only: one actual stage, one exact READY camera, separately
# toggle independently generated measured exterior geometry and edge shader.
var output:=""
func _initialize()->void:call_deferred("run")
func run()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
 if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
 DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
 var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
 for i in 4:await physics_frame
 g.career.progress.clean_stars[0]=2;g.career.progress.clean_scores[0]=1265
 if not g._career_set_stage(1,CareerProgress.Mode.CAREER):quit(3);return
 for i in 4:await physics_frame
 var w:MountainWorld=g.world;var p:RegionalTerrainScale=w.regional_profile
 var halo:HighlandSurveyExterior=w.highland_survey_exterior
 if p==null or not p.has_method("highland_survey_snapshot") or w.highland_survey_art==null or w.highland_survey_ecology==null or halo==null or halo.halo==null:quit(4);return
 var old:=HighlandSurveyExterior.new()
 if not old.setup(p,w.highland_survey_art,false):old.free();quit(5);return
 w.add_child(old)
 g.set_process(false);g.set_physics_process(false);g.camera.set_process(false);g.camera.set_physics_process(false)
 var eye:Vector3=g.camera.global_position;var look:Vector3=eye-g.camera.global_basis.z*10.;var fov:float=g.camera.fov
 g.camera.far=15000.;g.camera.global_position=eye;g.camera.look_at(look);g.camera.fov=fov
 w.sync_region(eye,Vector3.ZERO);w.highland_survey_ecology.sync(eye,true)
 await physics_frame;await process_frame;await process_frame
 for mode in 3:
  var label:String=["01-actual-OS50-edge-old","02-actual-halo-edge-old","03-actual-halo-edge-fixed"][mode]
  old.visible=mode==0;halo.visible=mode>0
  old.material.set_shader_parameter("exterior_source_bound_art",false)
  halo.material.set_shader_parameter("exterior_source_bound_art",mode==2)
  RenderingServer.render_loop_enabled=true
  for i in 3:await process_frame;await RenderingServer.frame_post_draw
  var rc:=root.get_texture().get_image().save_png(output.path_join(label+".png"))
  print("HIGHLAND MEASURED EDGE NATIVE ",JSON.stringify({"label":label,"save":rc,"eye":str(eye),"look":str(look),"fov":fov,"camera_far":g.camera.far,"source":p.get("field").manifest.original_float32_le_sha256,"old_visible":old.visible,"halo_visible":halo.visible,"edge_correction":halo.material.get_shader_parameter("exterior_source_bound_art"),"actual_triangles":old.triangles if old.visible else halo.triangles,"renderer":RenderingServer.get_current_rendering_method(),"ecology_instances":w.highland_survey_ecology.snapshot().instances,"stage_score":g.stage_score}))
  RenderingServer.render_loop_enabled=false
  if rc!=OK:quit(6);return
 quit()
