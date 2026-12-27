extends SceneTree
# Natural ordinary public releases under the explicit real canopy proxy
# scenery. The old no-canopy strict trajectory fixture is unchanged.
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("PASS " if ok else "FAIL ")+label);if not ok:failures+=1
func run()->void:
 Engine.max_fps=100
 var q:=Vector2(4140,1080);var heading:=0.
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--source-start="):
   var xy:=arg.trim_prefix("--source-start=").split(",");q=Vector2(xy[0].to_float(),xy[1].to_float())
  if arg.begins_with("--source-heading="):heading=arg.trim_prefix("--source-heading=").to_float()
 var runtime:=CareerRuntime.new();runtime.setup_exploration();set_meta("swiss_stage_runtime",runtime)
 var game:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
 for i in 12:await physics_frame
 var world:SwissTerrain=game.world;var landmarks:SwissLandmarks=game.landmarks
 check(game.state=="READY" and landmarks.regional_canopy_count>0,"actual measured canopy scenery enabled on legal stage")
 if landmarks.regional_canopy_count==0:quit(1);return
 var seen:Dictionary={};var seats:=0;var exact_sites:=true
 for k in landmarks.regional_canopy_sites:
  for site in landmarks.regional_canopy_sites[k]:
   if seen.has(site.id) or not bool(site.measured_canopy):exact_sites=false
   seen[site.id]=true;seats+=1
 check(exact_sites and seats==landmarks.regional_canopy_count,"all independently verified admitted canopy ids unique")
 check(landmarks.tree_count==int(landmarks.regional_canopy_stats.original_tree_count) and landmarks.forest_fill_count==int(landmarks.regional_canopy_stats.original_fill_count),"source supplement retains original physical tree registries")
 game.heading=heading
 var placed:Dictionary=await game.explore_place(q,"suv")
 print("SWISS CANOPY ORDINARY PLACEMENT ",JSON.stringify(placed))
 check(placed.get("ok",false),"actual normal public legal placement in measured canopy scene")
 if not placed.get("ok",false):quit(1);return
 if "--swiss-regional-road-source" in OS.get_cmdline_user_args():check(not placed.has("regional_source"),"verified nonroad placement retains ordinary source-stream behavior")
 if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
 for i in 5:await physics_frame
 check(game.launch(CareerLaunchProfile.speed_range(game.spec).y,heading),"actual normal public capped SUV launch in measured canopy scene")
 if game.state!="RUNNING":quit(1);return
 var canopy_hits:Dictionary={};var contacts:=0;var rays:=0;var misses:=0;var ground_error:=0.;var peak:=0.;var source_ticks:=0;var source_rays:=0;var trace:Array=[]
 var peak_trunks:=0;var source_trunks:=0;var unsafe_trunk:=0;var max_photo_layers:=0;var native_crossings:=0;var old_key:Vector2i=world.source_stream.key_at(q)
 for tick in 18000:
  await physics_frame
  var p:Vector3=game.tire.position
  peak=maxf(peak,game.tire.linear_velocity.length())
  if game.tire.get_colliding_bodies().size()>0:contacts+=1
  var micro:Vector2i=world.source_stream.key_at(Vector2(p.x,p.z))
  var owned:bool=world.source_stream.owns(Vector2(p.x,p.z))
  if owned:source_ticks+=1
  if micro!=old_key and owned and world.source_stream.owns_key(old_key):native_crossings+=1
  old_key=micro
  for h in game.tire.surface_manifolds:
   if not is_instance_valid(h.collider) or not h.collider.has_meta("swiss_source_canopy_id") or h.impulse<=.00001:continue
   var id:String=h.collider.get_meta("swiss_source_canopy_id")
   if not canopy_hits.has(id):canopy_hits[id]={"id":id,"tick":tick,"impulse_ns":h.impulse,"incoming":str(h.incoming),"outgoing":str(h.velocity),"point":str(h.point)}
  if tick%30==0:
   var y:=world.height(p.x,p.z)
   var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+2.,p.z),Vector3(p.x,y-2.,p.z),1,[game.tire.get_rid()])
   var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
   # An actual trunk can legitimately overlap a downward probe. Retest
   # terrain by excluding only actual scene objects, never invent a height.
   if not hit.is_empty() and not hit.collider.is_in_group("swiss_snow_surface"):
    ray.exclude=[game.tire.get_rid(),hit.collider.get_rid()];hit=root.world_3d.direct_space_state.intersect_ray(ray)
   if not hit.is_empty() and hit.collider.is_in_group("swiss_snow_surface"):
    rays+=1;ground_error=maxf(ground_error,absf(y-hit.position.y));if owned:source_rays+=1
   else:misses+=1
   peak_trunks=maxi(peak_trunks,landmarks.active_trunks.size())
   var count:=0
   for id in landmarks.active_trunks:
    var body:StaticBody3D=landmarks.active_trunks[id]
    if not body.has_meta("swiss_source_canopy_id"):continue
    count+=1
    if not seen.has(id) or body.collision_layer!=1 or absf(body.position.y-world.height(body.position.x,body.position.z))>.002:unsafe_trunk+=1
   source_trunks=maxi(source_trunks,count)
   if world.regional_photo!=null:max_photo_layers=maxi(max_photo_layers,int(world.regional_photo.snapshot().active.size()))
   trace.append({"tick":tick,"p":[p.x,p.y,p.z],"speed":game.tire.linear_velocity.length(),"score":game.stage_score,"target_hits":game.hit_ids.size(),"owned":owned})
  if game.state!="RUNNING":break
 check(game.state=="RUN COMPLETE","actual ordinary release reaches natural supported rest")
 check(game.path_length>2. and contacts>0 and rays>0 and ground_error<.002 and misses==0,"actual terrain support/ray agreement and normal rolling")
 check(unsafe_trunk==0,"all actual live source trunks have aligned terrain-matching physical seats")
 check(not game.hit_ids.keys().any(func(id):return str(id).begins_with("SWISS-FOREST-SOURCE-")),"source landscape trunks do not grant invented gameplay target score")
 check(max_photo_layers<=4 and world.source_stream.snapshot().live_source_microtiles<=2,"actual source physics and texture residency remain bounded")
 print("SWISS CANOPY NATURAL WITNESS ",JSON.stringify({"launch":[q.x,q.y],"heading":heading,"path_m":game.path_length,"peak_speed_mps":peak,"target_score":game.stage_score,"target_hits":game.hit_ids.size(),"state":game.state,"contacts":contacts,"ground_rays":rays,"native_ground_rays":source_rays,"ground_misses":misses,"ground_max_error_m":ground_error,"native_query_ticks":source_ticks,"native_internal_crossings":native_crossings,"peak_trunks":peak_trunks,"peak_source_trunks":source_trunks,"trunk_failures":unsafe_trunk,"source_tree_hits":canopy_hits,"stats":landmarks.regional_canopy_stats,"trace":trace}))
 game.queue_free();for i in 3:await process_frame
 quit(0 if failures==0 else 1)
