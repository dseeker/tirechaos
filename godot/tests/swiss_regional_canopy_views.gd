extends SceneTree
# Actual native stage comparison at matched real public placement and two
# identical diagnostic camera poses. No synthetic composite or scene edit.
var game:Node3D
var out:=""
var failures:=0
var max_extra_trunks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("PASS " if ok else "FAIL ")+label);if not ok:failures+=1
func capture(label:String,kind:String)->void:
 RenderingServer.render_loop_enabled=true
 for i in 24:await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image();check(img.save_png(out.path_join(label+".png"))==OK,"actual native matched canopy view "+label)
 var a:CameraAttributesPhysical=game.director.attributes
 var s:Dictionary=game.landmarks.regional_canopy_stats
 if is_instance_valid(game.landmarks.regional_canopy_extra_trunks):
  max_extra_trunks=maxi(max_extra_trunks,game.landmarks.regional_canopy_extra_trunks.multimesh.visible_instance_count)
  var exact:=true;var measured_active:=0
  for id in game.landmarks.active_trunks:
   var b:StaticBody3D=game.landmarks.active_trunks[id]
   if not b.has_meta("swiss_source_canopy_id"):continue
   measured_active+=1
   var collision:=b.get_child(0) as CollisionShape3D
   var shape:=collision.shape as CylinderShape3D
   var desired:=Transform3D(Basis.IDENTITY.scaled(Vector3(shape.radius,shape.height,shape.radius)),collision.global_position)
   var actual:Transform3D=game.landmarks.regional_canopy_trunk_records.get(id,Transform3D.IDENTITY)
   if not game.landmarks.regional_canopy_trunk_records.has(id) or not actual.is_equal_approx(desired):exact=false
  check(exact and measured_active==game.landmarks.regional_canopy_trunk_records.size(),"all live source physical trunks match actual rendered MultiMesh transforms "+label)
  print("SWISS CANOPY VISIBLE TRUNKS ",JSON.stringify({"label":label,"active_measured":measured_active,"exact_visible":game.landmarks.regional_canopy_trunk_records.size(),"beyond_crown_lod":game.landmarks.regional_canopy_extra_trunks.multimesh.visible_instance_count}))

 print("SWISS CANOPY VIEW ",JSON.stringify({"label":label,"kind":kind,"camera":str(game.director.global_transform),"tire":str(game.tire.global_transform),"focal_mm":a.frustum_focal_length,"shutter":a.exposure_shutter_speed,"aperture":a.exposure_aperture,"iso":a.exposure_sensitivity,"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"source_sites":game.landmarks.regional_canopy_count,"exact_source_trunk_visuals":game.landmarks.regional_canopy_trunk_records.size(),"stats":s,"actual_renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name()}))
 RenderingServer.render_loop_enabled=false
func diagnostic(label:String,p:Vector2,elev:float,target:Vector2,target_elev:float)->void:
 var ground:=Vector3(p.x,game.world.height(p.x,p.y),p.y)
 game.world.request_chunks(ground);game.landmarks.sync(ground)
 var eye:=ground+Vector3.UP*elev
 var look:=Vector3(target.x,game.world.height(target.x,target.y)+target_elev,target.y)
 game.director.global_position=eye;game.director.look_at(look)
 var cam:CameraAttributesPhysical=game.director.attributes
 cam.frustum_focal_length=35.;cam.frustum_focus_distance=eye.distance_to(look)
 await capture(label,"fixed physical game-world diagnostic camera, not rolling")
func run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
 if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
 DirAccess.make_dir_recursive_absolute(out);RenderingServer.render_loop_enabled=false
 var runtime:=CareerRuntime.new();runtime.setup_exploration();set_meta("swiss_stage_runtime",runtime)
 game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
 for i in 12:await physics_frame
 game.heading=57.
 var placed:Dictionary=await game.explore_place(Vector2(3380,430),"suv")
 check(placed.get("ok",false),"actual public legal placement in measured clearing")
 if not placed.get("ok",false):quit(1);return
 if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
 for i in 12:await physics_frame
 var expected:bool="--swiss-regional-canopy-source" in OS.get_cmdline_user_args()
 check((game.landmarks.regional_canopy_count>0)==expected,"actual source canopy flag controls candidate only")
 paused=true
 await capture("01-public-clearing-ready","actual public exploration ready camera")
 for c in game.get_children():
  if c is CanvasLayer:c.visible=false
 await diagnostic("02-measured-forest-approach",Vector2(3480,500),8.,Vector2(3880,760),8.)
 await diagnostic("03-measured-forest-valley",Vector2(4000,850),95.,Vector2(3890,1010),15.)
 if expected:check(max_extra_trunks>0,"actual dense native canopy witnesses exact source trunks beyond crown LOD budget")
 game.queue_free();paused=false;for i in 3:await process_frame
 quit(0 if failures==0 else 1)
