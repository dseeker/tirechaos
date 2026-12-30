extends SceneTree
# Bounded real native stock cost diagnostic from previously exact source. Real public UI and Space only;
# no direct target/physics/score/time/camera/state modification.
const FLAGS:=["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--highland-light-normal-field","--regional-ground-ecology","--regional-woodland-groves","--dolomite-strata","--caldera-eroded","--caldera-lithofacies","--caldera-expedition-targets","--caldera-lava-art","--caldera-lava-art-refined","--true-scale-swiss","--swiss-survey-detail","--swiss-village-realist","--swiss-surveyed-skyline","--swiss-exterior-dtm","--true-scale-everest"]
var g:Node3D
var output:FileAccess
var checks:=0
var bad:=0
var launch_frame:=0
var last_tick:=-1
const REVISION="18837fd173b2529ee29340345fc80202096f698d"
var headless:=true
var original_render:=true
var profile_start_usec:=0
var draws_before:=0
var actual_pre_callbacks:=0
var actual_post_callbacks:=0
var measuring:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func tf(t:Transform3D)->Dictionary:return {"origin":v(t.origin),"basis":[v(t.basis.x),v(t.basis.y),v(t.basis.z)]}
func record(kind:String,data:Dictionary,flush:=false)->void:
	if output==null:return
	output.store_line(JSON.stringify({"kind":kind,"data":data}))
	if flush:output.flush()
func key(down:bool)->InputEventKey:
	var e:=InputEventKey.new();e.pressed=down;e.keycode=KEY_SPACE;e.physical_keycode=KEY_SPACE
	return e
func shape_row(node:CollisionShape3D)->Dictionary:
	var s:=node.shape
	var data:Dictionary={"transform":tf(node.transform),"disabled":node.disabled,"class":s.get_class() if s!=null else ""}
	if s is BoxShape3D:data["size"]=v(s.size)
	elif s is CylinderShape3D or s is CapsuleShape3D:data["radius"]=s.radius;data["height"]=s.height
	elif s is SphereShape3D:data["radius"]=s.radius
	elif s is ConvexPolygonShape3D:
		var points:Array=[]
		for p in s.points:points.append(v(p))
		data["points"]=points
	return data
func shapes(node:Node)->Array:
	var out:Array=[]
	for n in node.get_children():
		if n is CollisionShape3D:out.append(shape_row(n))
	return out
func target_snapshot(full:=false)->Array:
	var out:Array=[]
	for t:Node in g.world.targets.get_children():
		if not t is DescentTarget:continue
		var actual:=t as DescentTarget
		var row:Dictionary={"id":actual.target_id,"kind":actual.kind,"catalog_id":actual.prop_catalog_id,"material_kind":actual.impact_material_kind(),"broken":actual.broken,"visible":actual.visible,"layer":actual.collision_layer,"mask":actual.collision_mask,"transform":tf(actual.global_transform),"mass":actual.prop_mass,"light_mass":actual.career_light_mass}
		if full:row["shapes"]=shapes(actual)
		if is_instance_valid(actual.light_body):
			row["light_body"]={"transform":tf(actual.light_body.global_transform),"mass":actual.light_body.mass,"parked":actual.light_body.parked,"layer":actual.light_body.collision_layer,"mask":actual.light_body.collision_mask}
			if full:row["light_body"]["shapes"]=shapes(actual.light_body)
		out.append(row)
	out.sort_custom(func(a:Dictionary,b:Dictionary):return a.id<b.id)
	return out
func body_row()->Dictionary:
	return {"tick":int(g.tick),"actual_physics_frame":Engine.get_physics_frames(),"launch_relative_physics_frame":Engine.get_physics_frames()-launch_frame,
		"actual_process_frame":Engine.get_process_frames(),"time":g.time,"time_scale":Engine.time_scale,"paused":paused,
		"distance":g.distance,"path":g.total_path,"tire":tf(g.tire.global_transform),"velocity":v(g.tire.linear_velocity),"angular_velocity":v(g.tire.angular_velocity),
		"world_life_clock":g.world.life_clock,"score":g.stage_score,"impact_count":g.impact_count,"fixed_hits":g.fixed_hit_count,"hits":g.career_hits.hits.duplicate(true),
		"audio_events":g.foley.audio_events,"state":g.state,"shots":g.shots,"run_id":g.run_id}
func profile_row()->Dictionary:
	var current_tick:int=int(g.tick) if is_instance_valid(g) else -1
	return {"monotonic_usec":Time.get_ticks_usec(),"actual_physics_frame":Engine.get_physics_frames(),"actual_process_frame":Engine.get_process_frames(),"actual_engine_frames_drawn":Engine.get_frames_drawn(),"actual_game_tick":current_tick,"actual_render_loop_enabled":RenderingServer.render_loop_enabled,"actual_setup_cpu_ms":RenderingServer.get_frame_setup_time_cpu(),"actual_viewport_cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) if measuring else 0.,"actual_viewport_gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()) if measuring else 0.,"actual_process_monitor_s":Performance.get_monitor(Performance.TIME_PROCESS),"actual_physics_monitor_s":Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS),"actual_draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"actual_draw_primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"root_taa":root.use_taa,"root_render_scale":root.scaling_3d_scale,"root_msaa":root.msaa_3d}
func pre_draw()->void:
	actual_pre_callbacks+=1;record("actual_pre_draw",profile_row(),true)
func post_draw()->void:
	actual_post_callbacks+=1;record("actual_post_draw",profile_row(),true)
func stop(code:int)->void:
	if RenderingServer.frame_pre_draw.is_connected(pre_draw):RenderingServer.frame_pre_draw.disconnect(pre_draw)
	if RenderingServer.frame_post_draw.is_connected(post_draw):RenderingServer.frame_post_draw.disconnect(post_draw)
	if measuring:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),false)
	if is_instance_valid(g):g.trace.close()
	if output!=null:output.close()
	RenderingServer.render_loop_enabled=original_render
	print("NATIVE LEGAL PREFIX COST checks=",checks," errors=",bad)
	quit(code if bad==0 else 1)
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	var revision:="";var out:="";var trace_path:=""
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--review-revision="):revision=a.trim_prefix("--review-revision=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	headless="--review-physics-only" in args
	var allowed:PackedStringArray=["--v04-world-preview","--review-native-acquisition-cost"]
	if headless:allowed.append("--review-physics-only")
	var bare:PackedStringArray=[]
	for a in args:
		if not a.contains("="):bare.append(a)
	bare.sort();allowed.sort()
	if revision!=REVISION or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or headless!=(DisplayServer.get_name()=="headless") or Engine.physics_ticks_per_second!=120 or bare!=allowed or args.size()!=allowed.size()+4 or "--trace-stride=1" not in args:quit(2);return
	if not headless and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	output=FileAccess.open(out.path_join("observations.jsonl"),FileAccess.WRITE)
	if output==null:quit(2);return
	check(not ImpactContactAtlas.scoped_impact_only_active() and not ExperimentalFeatures.runtime_requested(&"impact_textured_dust") and not SurfaceParticleAtlas.enabled() and not MaterialShardFX.enabled(),"actual stock material flags only")
	record("setup",{"runtime_revision":REVISION,"engine":Engine.get_version_info(),"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_driver":RenderingServer.get_current_rendering_driver_name(),"actual_gpu":RenderingServer.get_video_adapter_name(),"actual_audio_driver":AudioServer.get_driver_name(),"headless":headless,"cli":Array(args),"diagnostic_only":true,"physical_pose_edited":false},true)
	if bad:stop(2);return
	# Replicate prior sampled source native: request no presents before
	# capture window. But observe every actual draw signal, even disabled
	# render_loop, because engine may flush pending resources without swap.
	RenderingServer.frame_pre_draw.connect(pre_draw)
	RenderingServer.frame_post_draw.connect(post_draw)
	if not headless:
		RenderingServer.render_loop_enabled=false
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
		measuring=true
	profile_start_usec=Time.get_ticks_usec();draws_before=Engine.get_frames_drawn()
	record("before_scene",profile_row(),true)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	record("scene_instantiated",profile_row(),true)
	for i in 5:await physics_frame
	record("source_ready_profile",profile_row(),true)
	var profile:RegionalTerrainScale=g.world.regional_profile
	check(Array(WorldPreviewProfile.selected())==FLAGS and profile!=null and profile.stage==0 and profile.dimensions()==Vector2(1440,960),"actual same official map and all 19 flags")
	check(g.state=="READY" and g.next_gen_career and g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36) and g.shots==5 and g.run_id==0 and g.stage_score==0 and g.career_hits.hits.is_empty() and g.slow_enabled,"actual fresh career and ordinary default cinema")
	check(g.tire.position.distance_to(Vector3(-12,144.323715209961,0))<.001 and g.power_slider.max_value==13.0,"actual fresh original spawn")
	check(g.trace.file!=null and g.trace.path==trace_path,"actual existing LabTrace started")
	g.power_slider.value=g.power_slider.max_value;g.aim_slider.value=0.
	check(g.power_slider.value==13.0 and g.aim_slider.value==0.,"actual legal original UI values")
	if bad:stop(4);return
	launch_frame=Engine.get_physics_frames()
	root.push_input(key(true),true);root.push_input(key(false),true)
	check(g.state=="RUNNING" and g.run_id==1 and g.shots==4 and not g.tire.freeze and is_equal_approx(g.tire.linear_velocity.length(),13.0) and g.tick==0,"actual one public Space at legal tick0")
	record("launch",body_row(),true);record("source_launch_profile",profile_row(),true)
	if bad:stop(4);return
	last_tick=0
	for i in 68:
		await physics_frame
		if g.tick!=last_tick:
			check(g.tick==last_tick+1,"actual consecutive source solver tick "+str(g.tick));last_tick=g.tick
			record("tick",body_row(),true);record("tick_profile",profile_row(),true)
		if g.tick>=64 or g.state!="RUNNING":break
	check(g.tick==64 and g.state=="RUNNING" and g.career_hits.hits.is_empty() and g.stage_score==0 and Engine.time_scale==1.0,"actual original 64-tick moving prefix")
	check(headless or not RenderingServer.render_loop_enabled,"actual presentation requested disabled throughout")
	record("result",{"checks":checks,"failures":bad,"native_viewport_measurement":measuring,"actual_pre_draw_callbacks":actual_pre_callbacks,"actual_post_draw_callbacks":actual_post_callbacks,"actual_frames_drawn_delta":Engine.get_frames_drawn()-draws_before,"actual_elapsed_usec":Time.get_ticks_usec()-profile_start_usec,"last":profile_row(),"art_accepted":false},true)
	stop(int(bad>0))
