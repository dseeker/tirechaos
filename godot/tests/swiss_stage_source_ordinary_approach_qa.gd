extends SceneTree
# Actual unmodified public Free Exploration placement and legal tire launch.
# No transforms or forces after release. Source stream candidate is explicit.
const Runtime=preload("res://scripts/career_runtime.gd")
var failures:=0
var trace:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	Engine.max_fps=100
	# Distinguish legitimately absent optional data from explicit zero-byte
	# corruption without feeding an empty buffer to the engine decompressor.
	var worker:=SwissSurveyPatchBuilder.new()
	var probe_job:Dictionary={"base":SwissTerrain.DEM.elevation_m,"ponds":[],"key":Vector2i(1,1),"residual":PackedByteArray(),"source_path":"user://missing-swiss-source-fixture-20261226.bin"}
	var absent:Dictionary=worker.build(probe_job)
	check(not absent.valid and absent.status=="unavailable","missing optional file is distinct and never decompressed")
	var empty_path:="user://empty-swiss-source-fixture.bin"
	var empty:=FileAccess.open(empty_path,FileAccess.WRITE);empty.close()
	probe_job.source_path=empty_path
	var corrupt:Dictionary=worker.build(probe_job)
	check(not corrupt.valid and corrupt.status=="corrupt_empty","explicit empty corruption distinguished and never decompressed")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(empty_path))
	var runtime:CareerRuntime=Runtime.new();runtime.setup_exploration()
	set_meta("swiss_stage_runtime",runtime)
	var game:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	for i in 12:await physics_frame
	var world:SwissTerrain=game.world
	check(game.state=="READY" and world.source_stream!=null,"real Swiss stage ready with exact staged native source owner")
	if world.source_stream==null:quit(1);return
	var q:=Vector2(4140,1080);var heading:=0.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source-start="):
			var parts:=arg.trim_prefix("--source-start=").split(",")
			q=Vector2(parts[0].to_float(),parts[1].to_float())
		if arg.begins_with("--source-heading="):heading=arg.trim_prefix("--source-heading=").to_float()
	# Actual ordinary launch starts outside the source ownership trigger, no
	# review-only request_chunks or source prewarm. The game's rolling physics
	# alone chooses when the optional region is approached and acquired.
	check(not world.source_stream_owner,"original legacy terrain owns region before normal placement")
	game.heading=heading
	var placed:Dictionary=await game.explore_place(q,"suv")
	print("STAGE SOURCE PLACEMENT ",JSON.stringify(placed))
	check(placed.get("ok",false),"actual public legal exploration placement")
	if not placed.get("ok",false):quit(1);return
	if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
	for i in 5:await physics_frame
	check(not world.source_stream_owner and world.source_stream.active==null,"real normal launch starts outside source ownership, no source preload")
	var reason:=FreeExplorePlacement.release_safe(game,world,q,game.spec,deg_to_rad(heading-90.0))
	print("STAGE SOURCE RELEASE CHECK ",JSON.stringify({"heading":heading,"reason":reason,"panel_visible":game.exploration_panel.visible if is_instance_valid(game.exploration_panel) else false,"state":game.state}))
	check(game.launch(CareerLaunchProfile.speed_range(game.spec).y,heading),"actual public legal capped SUV launch")
	if game.state!="RUNNING":quit(1);return
	var last:Vector3=game.tire.position;var crossed:Dictionary={}
	var contacts:=0;var rays:=0;var misses:=0;var error:=0.;var peak_speed:=0.
	var entered_tick:=-1;var source_tick:=-1;var owner_tick:=-1;var max_bad:=0;var active_rays:=0;var entry_source_ready:=false
	for i in 14400:
		await physics_frame
		var p:Vector3=game.tire.position
		peak_speed=maxf(peak_speed,game.tire.linear_velocity.length())
		if world.source_stream_owner and owner_tick<0:owner_tick=i
		if world.source_stream.active!=null and source_tick<0:source_tick=i
		var inside:=p.x>=3840. and p.x<4320. and p.z>=800. and p.z<960.
		if inside and entered_tick<0:
			entered_tick=i
			entry_source_ready=world.source_stream_owner and world.source_stream.active!=null and world.source_stream.active.source.has(world.source_stream.key_at(Vector2(p.x,p.z)))
		if game.tire.get_colliding_bodies().size()>0:contacts+=1
		for border in [4040.,4000.,4160.]:
			if signf(last.x-border)!=signf(p.x-border) and p.z>=800. and p.z<=960. and not crossed.has(str(border)):
				crossed[str(border)]={"tick":i,"p":[p.x,p.y,p.z],"source_active":world.source_stream.active.source.keys() if world.source_stream.active!=null else []}
		last=p
		if i%30==0:
			var height:=world.height(p.x,p.z);var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,height+2.,p.z),Vector3(p.x,height-2.,p.z),1)
			var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and hit.collider.is_in_group("swiss_snow_surface"):
				rays+=1;error=maxf(error,absf(height-hit.position.y))
				if inside and world.source_stream_owner:active_rays+=1
			else:misses+=1
			max_bad=maxi(max_bad,int(world.source_stream.snapshot().bad_enabled_blocks))
			trace.append({"tick":i,"p":[p.x,p.y,p.z],"speed":game.tire.linear_velocity.length(),"score":game.stage_score,"hits":game.hit_ids.size(),"owner":world.source_stream_owner})
		if game.state!="RUNNING":break
	check(contacts>0 and rays>0 and error<.002,"actual tire contacts and ground ray/query agreement")
	check(owner_tick>=0 and source_tick>=owner_tick and entered_tick>owner_tick and entry_source_ready,"actual natural tire approach triggers distant safe ownership and source ready before entering strip")
	check(active_rays>0 and max_bad==0,"actual occupied source strip has no ghost/missing collision blocks")
	check(entered_tick>=0 and game.path_length>120.,"actual legal trajectory moves from original terrain into source strip")
	check(game.state=="RUN COMPLETE","actual stage reached supported natural rest")
	var result:Dictionary={"state":game.state,"ordinary_approach":true,"entry_source_ready":entry_source_ready,"owner_tick":owner_tick,"source_tick":source_tick,"entry_tick":entered_tick,"active_source_rays":active_rays,"max_bad_blocks":max_bad,"path_m":game.path_length,"peak_speed_mps":peak_speed,"score":game.stage_score,"hits":game.hit_ids.size(),"contact_ticks":contacts,"ground_rays":rays,"other_or_missed_rays":misses,"max_ground_error_m":error,"crossed":crossed,"stream":world.source_stream.snapshot(),"handoffs":world.source_stream.commit_history,"ownership":world.source_ownership_events,"trace":trace,"failures":failures}
	print("STAGE SOURCE STREAM WITNESS ",JSON.stringify(result))
	var f:=FileAccess.open("user://stage-source-stream-witness.json",FileAccess.WRITE);f.store_string(JSON.stringify(result))
	game.queue_free()
	for i in 3:await process_frame
	quit(0 if failures==0 else 1)
