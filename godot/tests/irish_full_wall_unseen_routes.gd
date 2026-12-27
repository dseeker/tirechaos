extends SceneTree
## Three separate unseen ordinary user aim/power inputs, no release-pose change.
## Both source options use the same physical time and existing user slow-motion-off control.
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
 for i in n:await physics_frame
func run()->void:
 var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(7)
 if not g.world.regional_profile is IrishDingleSourcePilot or g.state!="READY":quit(1);return
 var extension_requested:bool="--irish-dingle-full-source-wall" in OS.get_cmdline_user_args()
 if (g.world.dingle_pilot_art.source_wall_extension!=null)!=extension_requested:quit(2);return
 g.slow_enabled=false
 var plans:Array=[[248.0,7.0],[301.0,7.0],[322.0,7.0]];var rows:Array=[]
 for plan in plans:
  if g.state=="RESULTS":g.advance();await ticks(6)
  if g.state!="READY" or g.biome!=0:break
  g.aim_slider.value=plan[0];g.power_slider.value=plan[1];await physics_frame
  var pre:int=g.shots;g.launch()
  if g.state!="RUNNING" or g.shots!=pre-1:quit(3);return
  var observed:=0;var ext_contacts:=0;var ext_max:=0.;var old_contacts:=0
  while g.state=="RUNNING" and observed<36000:
   await physics_frame;observed+=1
   var art=g.world.dingle_pilot_art
   for c in g.tire.surface_manifolds:
    if c.collider==art.source_wall.body and float(c.impulse)>.00001:old_contacts+=1
    if art.source_wall_extension!=null and c.collider==art.source_wall_extension.body and art.source_wall_extension.is_source_shape(int(c.get("collider_shape",-1))) and float(c.impulse)>.00001:ext_contacts+=1;ext_max=maxf(ext_max,float(c.impulse))
  var row:Dictionary={"heading":g.aim_slider.value,"power":g.power_slider.value,"state":g.state,"failed":g.run_failed,"path_m":g.total_path,"time_s":g.time,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"actual_hits":g.career_hits.hits.duplicate(true),"actual_extension_manifolds":ext_contacts,"max_actual_extension_impulse_ns":ext_max,"actual_old_manifolds":old_contacts,"actual_position":str(g.tire.global_position),"actual_velocity":str(g.tire.linear_velocity)}
  rows.append(row);print("FULL WALL UNSEEN ORDINARY LEGAL ROUTE ",JSON.stringify(row))
  if g.state!="RESULTS":break
 print("FULL WALL UNSEEN ORDINARY OUTCOME ",JSON.stringify({"actual_routes":rows,"scope":"normal player career inputs and natural terminal, no scripted force/pose/score; slow motion disabled as actual user option"}));quit(0 if rows.size()==plans.size() and rows.all(func(r):return r.state=="RESULTS") else 4)
