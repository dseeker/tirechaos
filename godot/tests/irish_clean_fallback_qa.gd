extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
 var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
 for i in 7:await physics_frame
 if g.world.regional_profile is IrishDingleSourcePilot or g.world.dingle_pilot_art!=null or g.state!="READY":
  push_error("Expected original playable Irish fallback");quit(2);return
 var profile:String="authored" if g.world.regional_profile==null else g.world.regional_profile.get_script().resource_path
 var pose:Vector3=g.tire.global_position
 var input:Dictionary={"profile":profile,"start":str(pose),"mass":g.tire.mass,"stage":g.biome,"score":g.stage_score,"shots":g.shots}
 g.aim_slider.value=8.;g.power_slider.value=clampf(7.,g.power_slider.min_value,g.power_slider.max_value)
 await physics_frame
 var shots:int=g.shots;g.launch()
 if g.state!="RUNNING" or g.shots!=shots-1:push_error("Original fallback legal launch failed");quit(3);return
 for i in 360:await physics_frame
 var row:Dictionary={"before":input,"after":{"position":str(g.tire.global_position),"velocity":str(g.tire.linear_velocity),"time":g.time,"path":g.total_path,"score":g.stage_score,"hits":g.career_hits.hits,"state":g.state,"shots":g.shots}}
 print("DINGLE FALLBACK REAL ROUTE ",JSON.stringify(row))
 quit(0)
