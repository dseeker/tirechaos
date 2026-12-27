extends SceneTree
# Actual shared HUD sizing in Swiss Free Exploration. Public legal placement,
# real GUI pointer launch; no camera/physics mutation or screenshot crop.
var failures:=0
var out:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("PASS " if ok else "FAIL ")+label);if not ok:failures+=1
func ticks(n:int)->void:
 for i in n:await physics_frame
func click_at(pos:Vector2)->void:
 var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=pos;e.global_position=pos;e.pressed=true
 root.push_input(e,true);await process_frame
 e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=pos;e.global_position=pos
 root.push_input(e,true);await process_frame
func click(c:Control)->void:await click_at(c.get_global_rect().get_center())
func geometry(game:Node3D,label:String)->void:
 var vp:=root.get_visible_rect();var r:Rect2=game.hud.panel.get_global_rect();var status:Rect2=game.hud.status.get_global_rect();var launch:Rect2=game.exploration_launch_panel.get_global_rect()
 check(vp.grow(.5).encloses(r) and vp.grow(.5).encloses(status) and r.grow(.5).encloses(status),label+" actual rendered telemetry and full credit/status line fit viewport")
 check(game.hud.status.text.contains("PONDS") and game.hud.status.text.contains("swisstopo"),label+" actual complete Swiss telemetry text retained")
 check(not game.exploration_launch_panel.visible or (vp.grow(.5).encloses(launch) and not launch.intersects(r)),label+" actual launcher fits and has no telemetry overlap")
 print("SWISS HUD GEOMETRY ",JSON.stringify({"label":label,"window":str(DisplayServer.window_get_size()),"view":str(vp),"panel":str(r),"status":str(status),"status_text":game.hud.status.text,"launch":str(launch),"launch_visible":game.exploration_launch_panel.visible,"method":RenderingServer.get_current_rendering_method()}))
func snap(label:String)->void:
 if out.is_empty():return
 paused=true;RenderingServer.render_loop_enabled=true
 for i in 8:await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image();check(img.save_png(out.path_join(label+".png"))==OK and img.get_size()==DisplayServer.window_get_size(),"actual uncropped native window screenshot "+label)
 RenderingServer.render_loop_enabled=false;paused=false
func run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 RenderingServer.render_loop_enabled=false
 var runtime:=CareerRuntime.new();runtime.setup_exploration();set_meta("swiss_stage_runtime",runtime)
 change_scene_to_file("res://scenes/swiss_nextgen_stage.tscn");await scene_changed
 var game:Node3D=current_scene
 await ticks(12)
 check(game.state=="READY" and game.exploration_panel.visible,"actual Free Exploration map ready")
 game.heading=57.
 var placed:Dictionary=await game.explore_place(Vector2(3380,430),"suv")
 check(placed.get("ok",false),"actual public legal SUV placement in Swiss exploration scene")
 if not placed.get("ok",false):quit(1);return
 await click(game.exploration_panel.cancel_button);await ticks(12)
 check(not game.exploration_panel.visible and game.state=="READY","actual pointer closes map without launching")
 geometry(game,"READY")
 await snap("01-ready")
 var slider:HSlider=game.exploration_launch_panel.power_slider;var before:float=game.power;var rr:=slider.get_global_rect()
 await click_at(Vector2(lerpf(rr.position.x+5.,rr.end.x-5.,.25),rr.get_center().y))
 await ticks(4)
 print("SWISS HUD POINTER POWER before=",before," after=",game.power," slider=",slider.value)
 check(absf(game.power-before)>.25 and game.state=="READY" and game.tire.freeze,"actual pointer changes launch power but does not release tire")
 await click(game.exploration_launch_panel.launch_button);await ticks(20)
 check(game.state=="RUNNING" and not game.tire.freeze and not game.exploration_launch_panel.visible,"actual pointer Launch starts normal physical run and hides launcher")
 geometry(game,"RUNNING")
 await snap("02-running")
 check(game.tire.linear_velocity.length()>0.,"actual tire moving during running HUD capture")
 game.queue_free();for i in 3:await process_frame
 quit(0 if failures==0 else 1)
