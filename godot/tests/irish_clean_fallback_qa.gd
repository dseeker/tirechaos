extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
 if "--expect-one-worker" in OS.get_cmdline_user_args() and int(ProjectSettings.get_setting("threading/worker_pool/max_threads"))!=1:push_error("QA single-worker scheduler option was not actually loaded");quit(7);return
 print("DINGLE ACTUAL WORKER SETTING ",ProjectSettings.get_setting("threading/worker_pool/max_threads")," cpu=",OS.get_processor_count())
 var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
 for i in 7:await physics_frame
 if g.world.regional_profile is IrishDingleSourcePilot or g.world.dingle_pilot_art!=null or g.state!="READY":
  push_error("Expected original playable Irish fallback");quit(2);return
 var profile:String="authored" if g.world.regional_profile==null else g.world.regional_profile.get_script().resource_path
 var pose:Vector3=g.tire.global_position
 var input:Dictionary={"profile":profile,"start":str(pose),"mass":g.tire.mass,"stage":g.biome,"score":g.stage_score,"shots":g.shots}
 # The real user slow-motion option is disabled for this fixed simulation
 # parity test; native cinema wall-clock playback intentionally varies.
 # No body, pose, velocity, contact, score or physics property is injected.
 var first_hit:bool="--fallback-first-hit" in OS.get_cmdline_user_args()
 g.slow_enabled=first_hit
 g.aim_slider.value=8.;g.power_slider.value=clampf(7.,g.power_slider.min_value,g.power_slider.max_value)
 await physics_frame
 var shots:int=g.shots;g.launch()
 if g.state!="RUNNING" or g.shots!=shots-1:push_error("Original fallback legal launch failed");quit(3);return
 var sample_file:FileAccess
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--qa-physical-samples="):sample_file=FileAccess.open(arg.trim_prefix("--qa-physical-samples="),FileAccess.WRITE)
 if sample_file:sample_file.store_line(JSON.stringify({"tick":0,"p":LabTrace.vec(g.tire.global_position),"v":LabTrace.vec(g.tire.linear_velocity),"spin":LabTrace.vec(g.tire.angular_velocity),"rotation":LabTrace.vec(g.tire.rotation),"time":g.time}))
 var ticks:=0
 while (g.career_hits.hits.is_empty() if first_hit else g.time<3.0-.0000001) and g.state=="RUNNING" and ticks<1000:
  await physics_frame;ticks+=1
  if sample_file:sample_file.store_line(JSON.stringify({"tick":ticks,"p":LabTrace.vec(g.tire.global_position),"v":LabTrace.vec(g.tire.linear_velocity),"spin":LabTrace.vec(g.tire.angular_velocity),"rotation":LabTrace.vec(g.tire.rotation),"time":g.time,"hits":g.career_hits.hits}))
 if first_hit:
  if not g.career_hits.hits.has("B0-LIGHT-03"):push_error("Actual default cinematic first solver hit missing");quit(4);return
 elif absf(g.time-3.0)>.0000001 or Engine.time_scale!=1.:push_error("Exact fixed, unscaled physical sample time failed");quit(4);return
 var row:Dictionary={"before":input,"after":{"position":str(g.tire.global_position),"velocity":str(g.tire.linear_velocity),"time":g.time,"path":g.total_path,"score":g.stage_score,"hits":g.career_hits.hits,"state":g.state,"shots":g.shots,"actual_physics_ticks":ticks,"actual_slow_motion_enabled":g.slow_enabled}}
 if sample_file:sample_file.close()
 print("DINGLE FALLBACK REAL ROUTE ",JSON.stringify(row))
 quit(0)
