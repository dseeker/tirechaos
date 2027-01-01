extends SceneTree
## Independent first-session route. Launch real career using visible stock control signals.
## Never inject position/velocity/targets/score/entitlements or call collision handlers.
const HEADINGS=[-45,-25,-10,0,10,25,45]
const PROGRESS="user://descent_career_v2.cfg"
var game:Node3D
var base_profile:IrishRegionalTerrain
var old_profile:IrishRegionalTerrain
var failures:=0
var checks:=0

func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func options()->Dictionary:
	var result:Dictionary={"heading":0,"expected_default_speed":12.0,"arm":"","source_sha":""}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--first-run-heading="):result.heading=arg.trim_prefix("--first-run-heading=").to_int()
		if arg.begins_with("--broad-arm="):result.arm=arg.trim_prefix("--broad-arm=")
		if arg.begins_with("--source-sha="):result.source_sha=arg.trim_prefix("--source-sha=")
	return result

func arg_output()->String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--early-output="):return arg.trim_prefix("--early-output=")
	return "user://"
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func save_digest()->String:
	return FileAccess.get_sha256(PROGRESS) if FileAccess.file_exists(PROGRESS) else "absent"
func sample(step:int)->Dictionary:
	var v:Vector3=game.tire.linear_velocity
	var p:Vector3=game.tire.global_position
	var w:MountainWorld=game.world
	var hh:=Vector2(v.x,v.z)
	var supported:bool=game.tire.get_colliding_bodies().has(w.surface)
	var grade:Variant=null;var hit_y:Variant=null;var old_grade:Variant=null;var normal:Variant=null
	if absf(p.x)<=1280. and absf(p.z)<=480.:
		var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.30,p-Vector3.UP*(game.effective_spec().radius+1.6),1,[game.tire.get_rid()])
		var ray:=w.get_world_3d().direct_space_state.intersect_ray(query)
		if not ray.is_empty() and ray.collider==w.surface:
			var n:Vector3=ray.normal
			if n.is_finite() and n.y>.01 and Vector3(ray.position).is_finite():
				hit_y=ray.position.y;normal=vec(n)
				if hh.length()>.15:
					grade=-n.dot(Vector3(v.x,0.,v.z).normalized())/n.y
					var oldn:Vector3=base_profile.normal_at(p.x,p.z)
					old_grade=-oldn.dot(Vector3(v.x,0.,v.z).normalized())/oldn.y
	return {"physical_ground_y":hit_y,"physical_normal":normal,"physical_grade_along_travel":grade,"old_source_grade":old_grade,"absolute_physics_tick":Engine.get_physics_frames(),"actual_game_tick":game.tick,"source_delta":w.regional_profile.collision_height(p.x,p.z)-old_profile.collision_height(p.x,p.z),"energy_delta":w.regional_profile.collision_height(p.x,p.z)-base_profile.collision_height(p.x,p.z),"profile_ground_y":w.regional_profile.collision_height(p.x,p.z),"supported":supported,"horizontal_mps":hh.length(),"path_m":game.total_path,"step":step,"solver_s":float(step)/Engine.physics_ticks_per_second,"game_s":game.time,"position":vec(game.tire.global_position),"velocity":vec(v),"speed_mps":v.length(),"hit_count":game.career_hits.hits.size(),"score":game.stage_score,"state":game.state,"director":game.camera.director_snapshot(),"scale":Engine.time_scale}

func run()->void:
	var opts:=options()
	check(int(opts.heading) in HEADINGS and opts.arm in ["positive","negative"] and String(opts.source_sha).length()==40,"one predeclared heading and exact source arm")
	var initial_digest:=save_digest()
	check(initial_digest=="absent","isolated fresh profile; no preexisting career file")
	check(not FileAccess.file_exists("user://descent_career_v2.cfg.previous"),"no recovered profile")
	check(not FileAccess.file_exists("user://descent_scores.cfg"),"no legacy entitlement profile")
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 5:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.tire):
		check(false,"actual stage and physical tire failed to initialize");quit(1);return
	check(game.next_gen_career and game.biome==0 and game.state=="READY","actual fresh Ireland career ready")
	var profile:=game.world.regional_profile as IrishRegionalTerrain
	check(profile!=null and not profile.near_landforms_active and profile.broad_landforms_active and profile.early_district_active and profile.early_energy_active==(opts.arm=="positive") and profile.opw_field_relief_active and profile.lower_brook_active and profile.tributary_active and profile.bank_landforms_active and profile.far_geomorph_active and profile.glacial_meadow_active,"actual early source, broad ON, near explicit OFF, all prior terrain/water")
	base_profile=IrishRegionalTerrain.new();base_profile.configure();base_profile.early_energy_active=false
	old_profile=IrishRegionalTerrain.new();old_profile.configure();old_profile.early_energy_active=false;old_profile.early_district_active=false
	check(game.career.mode==0 and game.career.selected_id=="child_bike" and not game.career.progress.developer_sandbox,"actual clean child tire; no sandbox")
	check(game.career.progress.available_tires()==["child_bike"],"only genuinely earned starter")
	check(game.career_hits.hits.is_empty() and game.stage_score==0,"zero pre-launch hit ledger / score")
	check(is_equal_approx(game.speed,float(opts.expected_default_speed)) and is_equal_approx(game.power_slider.value,game.speed),"untouched real default 12m/s power control")
	check(is_zero_approx(game.aim) and is_zero_approx(game.aim_slider.value),"untouched zero-degree default aim control")
	check(game.launch_button.visible and not game.launch_button.disabled,"actual launch control visible and enabled")
	if int(opts.heading)!=0:game.aim_slider.value=float(opts.heading)
	check(is_equal_approx(rad_to_deg(game.aim),float(opts.heading)),"real UI aim signal accepted requested heading")
	var start:Vector3=game.tire.global_position
	var initial_power:float=game.speed
	var key:=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_SPACE
	game._unhandled_input(key)
	check(game.state=="RUNNING" and is_equal_approx(game.tire.linear_velocity.length(),initial_power),"real Space launch; initial velocity from stock controller")
	var begin_tick:=Engine.get_physics_frames()
	var frames:=75*Engine.physics_ticks_per_second
	var crossed:=false
	var observations:Array[Dictionary]=[sample(0)]
	for i in range(1,frames+1):
		await physics_frame
		crossed=crossed or game.tire.global_position.x>=160.
		# Observe actual source trace schedule (run-owned tick, not this driver's
		# local loop phase), plus original diagnostic and actual terminal.
		# The SceneTree physics_frame callback is before node physics callbacks.
		var due:bool=(int(game.tick)+1)%int(game.trace.stride)==0
		if due or i%12==0 or game.state!="RUNNING" or i==frames:observations.append(sample(i))
		if game.state!="RUNNING":break
	var hits:Dictionary=game.career_hits.hits.duplicate(true)
	check(observations.size()>=2,"real solver samples recorded")
	check(game.tire.global_position.is_finite() and game.tire.linear_velocity.is_finite(),"finite genuine physical state")
	check(game.career_hits.launches==1,"exactly one legal launch, no automatic extra shot")
	if game.state=="RUNNING":check(game.career.progress.available_tires()==["child_bike"] and save_digest()=="absent","no fabricated entitlement before actual terminal")
	else:check(game.state!="READY","actual terminal observed before reset; persisted awards independently verified from trace")
	for id in hits:
		var hit:Dictionary=hits[id]
		check(hit.speed_mps>=1.2 and hit.evidence_ns>0.0 and hit.launch==1,"physical credit %s"%id)
	var out:Dictionary={"source_sha":opts.source_sha,"arm":opts.arm,"energy_active":profile.early_energy_active,"early_active":profile.early_district_active,"broad_active":profile.broad_landforms_active,"near_active":profile.near_landforms_active,"x160_reached":crossed,"heading":opts.heading,"profile":str(game.world.regional_profile.get_script().resource_path) if game.world.regional_profile!=null else "compact","default_power_mps":initial_power,"launch_physics_tick":begin_tick,"physics_hz":Engine.physics_ticks_per_second,"start_position":vec(start),"observations":observations,"ledger":hits,"score":game.stage_score,"state":game.state,"save_before":initial_digest,"save_after":save_digest(),"checks":checks,"failures":failures}
	if FileAccess.file_exists(PROGRESS):
		var raw:=FileAccess.get_file_as_bytes(PROGRESS)
		var dest:=arg_output()
		var save:=FileAccess.open(dest.path_join("actual-career-save.cfg"),FileAccess.WRITE)
		if save==null:check(false,"cannot retain actual persisted career save witness")
		else:save.store_buffer(raw);save.close()
	print("IRISH_EARLY_ENERGY_EXTENDED_ROUTE "+JSON.stringify(out))
	game.trace.close()
	Engine.time_scale=1.0
	quit(1 if failures>0 else 0)

