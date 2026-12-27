extends SceneTree
# Actual public free exploration READY launch in known source clearing, no
# body or game state writes beyond normal placement. Capture the normal UI.
var failures:=0
var out:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("PASS " if ok else "FAIL ")+label);if not ok:failures+=1
func run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
 DirAccess.make_dir_recursive_absolute(out);RenderingServer.render_loop_enabled=false
 var runtime:=CareerRuntime.new();runtime.setup_exploration();set_meta("swiss_stage_runtime",runtime)
 var game:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
 for i in 12:await physics_frame
 game.heading=57.;var placed:Dictionary=await game.explore_place(Vector2(3380,430),"suv")
 check(placed.get("ok",false),"actual public legal source clearing placement")
 if not placed.get("ok",false):quit(1);return
 if "--swiss-regional-road-source" in OS.get_cmdline_user_args():check(not placed.has("regional_source"),"verified nonroad placement retains ordinary source-stream behavior")
 if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
 for i in 12:await physics_frame
 var p:Transform3D=game.tire.global_transform
 var pixel:Vector2=game.director.unproject_position(game.tire.global_position)
 var view:=root.get_visible_rect();var uv:=pixel/view.size
 var launch:Rect2=game.exploration_launch_panel.get_global_rect()
 check(game.state=="READY" and game.tire.freeze and game.tire.linear_velocity.length()==0.,"actual stationary tire ready without launch")
 check(game.director.is_position_in_frustum(game.tire.global_position) and uv.y<.70 and not launch.has_point(pixel),"actual READY tire projects above the real launcher UI")
 print("SWISS READY FRAMING ",JSON.stringify({"subject_fraction":[uv.x,uv.y],"launcher":str(launch),"camera":str(game.director.global_transform),"tire":str(p),"camera_policy":game.regional_canopy_camera.snapshot() if game.regional_canopy_camera!=null else {}}))
 paused=true;RenderingServer.render_loop_enabled=true;for i in 24:await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image();check(image.save_png(out.path_join("01-actual-source-clearing-ready.png"))==OK,"actual native uncropped source READY image")
 check(game.tire.global_transform==p,"actual stationary tire unchanged during capture")
 game.queue_free();paused=false;RenderingServer.render_loop_enabled=false;for i in 3:await process_frame
 quit(0 if failures==0 else 1)
