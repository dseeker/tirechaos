extends SceneTree
# Actual normal public exploration placement and legal release, no
# mesh/collider/test-only trajectory writes. Normal per-tick stage streaming.
const Runtime=preload("res://scripts/career_runtime.gd")
var failures:=0
var trace:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	Engine.max_fps=100
	var runtime:CareerRuntime=Runtime.new();runtime.setup_exploration()
	set_meta("swiss_stage_runtime",runtime)
	var game:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	for i in 12:await physics_frame
	var world:SwissTerrain=game.world
	check(game.state=="READY" and world.regional_source and world.source_stream!=null,"real Swiss stage ready with verified contiguous region")
	if not world.regional_source or world.source_stream==null:quit(1);return
	var initial:Dictionary=world.source_stream.snapshot()
	check(initial.source_region_key_count==49 and initial.eligible_source_count==47 and initial.live_source_microtiles==0,"49 source data tiles available; two authored tarn tiles protected; no expanded startup source collision")
	var outside:Dictionary=await world.prepare_regional_exploration_destination(Vector2(4620,1080),270.)
	check(not outside.ready and outside.status=="not_in_optional_region" and outside.wait_ms==0,"ordinary destination outside verified region has unchanged immediate fallback")
	var protected:Dictionary=await world.prepare_regional_exploration_destination(Vector2(4400,470),270.)
	check(not protected.ready and protected.status=="not_in_optional_region" and protected.wait_ms==0,"authored tarn location keeps original fallback without source acquisition")
	var q:=Vector2(4060,920);var heading:=270.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source-start="):
			var parts:=arg.trim_prefix("--source-start=").split(",")
			q=Vector2(parts[0].to_float(),parts[1].to_float())
		if arg.begins_with("--source-heading="):heading=arg.trim_prefix("--source-heading=").to_float()
	game.heading=heading
	var placed:Dictionary=await game.explore_place(q,"suv")
	print("REGIONAL SOURCE PLACEMENT ",JSON.stringify(placed))
	check(placed.get("ok",false),"actual public legal exploration placement")
	if not placed.get("ok",false):quit(1);return
	if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
	for i in 5:await physics_frame
	var readiness:Dictionary=placed.get("regional_source",{})
	check(bool(readiness.get("ready",false)) and int(readiness.get("wait_ms",9999))<=4000 and world.source_stream.owns(q),"normal public destination waits for actual safe native source before exact placement")
	check(world.source_stream.current_keys().size()==2,"actual source-ready public placement has two cardinal source neighbors resident")
	var prelaunch_commits:int=world.source_stream.commit_history.size()
	var reason:=FreeExplorePlacement.release_safe(game,world,q,game.spec,deg_to_rad(heading-90.0))
	print("REGIONAL SOURCE RELEASE CHECK ",JSON.stringify({"heading":heading,"reason":reason,"panel_visible":game.exploration_panel.visible if is_instance_valid(game.exploration_panel) else false,"state":game.state}))
	check(game.launch(CareerLaunchProfile.speed_range(game.spec).y,heading),"actual public legal capped SUV launch")
	if game.state!="RUNNING":quit(1);return
	var last:Vector3=game.tire.position;var crossed:Dictionary={}
	var contacts:=0;var rays:=0;var misses:=0;var error:=0.;var peak_speed:=0.
	var active_rays:=0;var max_bad:=0;var max_live:=0;var visited_owned:Dictionary={}
	var legacy_dup:=0;var native_queries:=0;var min_support:=INF;var max_handoff_jump:=0.;var native_crossings:=0
	for i in 18000:
		await physics_frame
		var p:Vector3=game.tire.position
		peak_speed=maxf(peak_speed,game.tire.linear_velocity.length())
		if game.tire.get_colliding_bodies().size()>0:contacts+=1
		var nkey:Vector2i=world.source_stream.key_at(Vector2(p.x,p.z))
		var prev_key:Vector2i=world.source_stream.key_at(Vector2(last.x,last.z))
		var native:bool=world.source_stream.owns(Vector2(p.x,p.z))
		if native:
			visited_owned[nkey]=true;native_queries+=1
			if world.detail_patch_nodes.has(nkey):legacy_dup+=1
		if prev_key!=nkey and native:
			crossed[str(prev_key)+"→"+str(nkey)]={"tick":i,"p":[p.x,p.y,p.z],"source_active":world.source_stream.current_keys(),"internal_native":world.source_stream.owns_key(prev_key)}
			if world.source_stream.owns_key(prev_key):native_crossings+=1
		last=p
		if i%30==0:
			var height:=world.height(p.x,p.z);var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,height+2.,p.z),Vector3(p.x,height-2.,p.z),1)
			var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and hit.collider.is_in_group("swiss_snow_surface"):
				rays+=1;error=maxf(error,absf(height-hit.position.y))
				if native:active_rays+=1
			else:misses+=1
			var snap:Dictionary=world.source_stream.snapshot()
			max_bad=maxi(max_bad,int(snap.bad_enabled_blocks));max_live=maxi(max_live,int(snap.live_source_microtiles))
			trace.append({"tick":i,"p":[p.x,p.y,p.z],"speed":game.tire.linear_velocity.length(),"score":game.stage_score,"hits":game.hit_ids.size(),"owned":native,"source_keys":world.source_stream.current_keys()})
		if game.state!="RUNNING":break
	var handoffs:Array=world.source_stream.commit_history;var cardinal_pairs:=true
	for h in handoffs:
		if float(h.safe_clearance_m)>=0.:min_support=minf(min_support,float(h.safe_clearance_m))
		max_handoff_jump=maxf(max_handoff_jump,float(h.probe_query_jump_m))
		var keys:Array=h.active_microtiles
		if keys.size()==2:
			var a:Vector2i=keys[0];var b:Vector2i=keys[1]
			if absi(a.x-b.x)+absi(a.y-b.y)!=1:cardinal_pairs=false
	check(contacts>0 and rays>0 and error<.002 and misses==0,"actual tire contacts and ground ray/query agreement without missed ground")
	check(active_rays>0 and visited_owned.size()>=2,"actual normal trajectory occupies multiple native source microtiles")
	check(prelaunch_commits>=1 and handoffs.size()>=prelaunch_commits and min_support>=18. and max_handoff_jump<.00015,"actual source-ready placement and subsequent ownership transfers occur only outside tire clearance, without local query jumps")
	check(cardinal_pairs,"every actual source ownership window is a cardinally contiguous pair or a single tile")
	check(native_crossings>=1,"actual tire crosses at least one internal seam with both neighboring native tiles active")
	check(max_bad==0 and legacy_dup==0 and max_live<=2,"bounded maximum two source microtiles and no duplicate active legacy/source owners")
	check(game.state=="RUN COMPLETE","actual stage reached supported natural rest")
	var result:Dictionary={"state":game.state,"source_ready_public_placement":readiness,"prelaunch_commits":prelaunch_commits,"path_m":game.path_length,"peak_speed_mps":peak_speed,"score":game.stage_score,"hits":game.hit_ids.size(),"contact_ticks":contacts,"ground_rays":rays,"native_ground_rays":active_rays,"native_query_ticks":native_queries,"native_internal_crossings":native_crossings,"max_handoff_query_jump_m":max_handoff_jump,"other_or_missed_rays":misses,"max_ground_error_m":error,"crossed":crossed,"visited_owned":visited_owned.keys(),"max_live_source_microtiles":max_live,"duplicate_legacy_owner_ticks":legacy_dup,"max_bad_blocks":max_bad,"stream":world.source_stream.snapshot(),"handoffs":handoffs,"ownership":world.source_ownership_events,"trace":trace,"failures":failures}
	print("REGIONAL SOURCE WITNESS ",JSON.stringify(result))
	game.queue_free()
	for i in 3:await process_frame
	quit(0 if failures==0 else 1)
