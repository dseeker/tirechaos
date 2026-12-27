extends SceneTree
## Actual game scene entry/exit and explicit positive/negative process flag,
## not a synthetic terrain probe. Existing legal career unlock setup only.
var g:Node3D
var output:=""
var expected:=false
var bad:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
 for i in n:await process_frame
func check(ok:bool,label:String)->void:
 bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func view(label:String)->void:
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw;await process_frame
 await RenderingServer.frame_post_draw;await process_frame
 var image:=root.get_texture().get_image()
 check(image!=null and not image.is_empty() and image.save_png(output.path_join(label+".png"))==OK,"actual native game framebuffer "+label)
 RenderingServer.render_loop_enabled=false
 await process_frame
func verify_source(label:String)->void:
 var w:MountainWorld=g.world
 var bridge:HighlandTerrain3DBridge=w.highland_clipmap
 check(w.regional_profile is HighlandSurveyTerrain,"actual source stage "+label)
 check((is_instance_valid(bridge) and bridge.enabled)==expected,"actual requested plugin "+label)
 if expected and is_instance_valid(bridge) and bridge.enabled:
  var snap:=bridge.snapshot()
  check(snap.pinned_invalid_region_guard and snap.uniform_acceptance_evidence=="active_native_readback" and snap.eligible_source_tiles==69 and snap.collision_mode==0,"actual native active safety/ownership readback "+label)
  check(not bridge.uses_plugin_visual(Vector2(g.tire.global_position.x,g.tire.global_position.z)),"actual original near tire geometry "+label)
  print("HIGHLAND TERRAIN3D NATIVE LIFECYCLE ",JSON.stringify({"label":label,"snapshot":snap,"camera":str(g.camera.global_transform),"tire":str(g.tire.global_transform),"score":g.stage_score}))
 else:
  check(not bool(w.ground_material.get_shader_parameter("highland_clip_enabled")),"actual original visible material "+label)
 await view(label)
func run()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
 expected="--expect-terrain3d" in OS.get_cmdline_user_args()
 if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
 RenderingServer.render_loop_enabled=false
 DirAccess.make_dir_recursive_absolute(output)
 g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(10)
 g.career.progress.clean_stars[0]=2;g.career.progress.clean_scores[0]=1265
 check(g._career_set_stage(1,CareerProgress.Mode.CAREER),"actual legal source first entry")
 await ticks(14);await verify_source("01-first-source")
 var old:HighlandTerrain3DBridge=g.world.highland_clipmap
 check(g._career_set_stage(0,CareerProgress.Mode.CAREER),"actual legal exit to original Irish stage")
 await ticks(14)
 check(not is_instance_valid(old) and not is_instance_valid(g.world.highland_clipmap),"actual old source addon freed, no backend on other stage")
 check(g._career_set_stage(1,CareerProgress.Mode.CAREER),"actual legal reentry source stage")
 await ticks(14);await verify_source("02-reenter-source")
 g.queue_free();await ticks(4)
 print("HIGHLAND TERRAIN3D NATIVE LIFECYCLE COMPLETE failures=",bad)
 quit(int(bad>0))
