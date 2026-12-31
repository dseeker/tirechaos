extends SceneTree
## Independent first-session route. Launch real career using visible stock control signals.
## Never inject position/velocity/targets/score/entitlements or call collision handlers.
const HEADINGS=[-45,-25,-10,0,10,25,45]
const PROGRESS="user://descent_career_v2.cfg"
var game:Node3D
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

func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func save_digest()->String:
	return FileAccess.get_sha256(PROGRESS) if FileAccess.file_exists(PROGRESS) else "absent"
func sample(step:int)->Dictionary:
	var v:Vector3=game.tire.linear_velocity
	return {"step":step,"solver_s":float(step)/Engine.physics_ticks_per_second,"game_s":game.time,"position":vec(game.tire.global_position),"velocity":vec(v),"speed_mps":v.length(),"hit_count":game.career_hits.hits.size(),"score":game.stage_score,"state":game.state,"director":game.camera.director_snapshot(),"scale":Engine.time_scale}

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
	check(profile!=null and not profile.near_landforms_active and profile.broad_landforms_active==(opts.arm=="positive") and profile.opw_field_relief_active and profile.lower_brook_active and profile.tributary_active and profile.bank_landforms_active and profile.far_geomorph_active and profile.glacial_meadow_active,"actual broad source flag, near explicit OFF, all prior terrain/water")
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
		crossed=game.tire.global_position.x>=160.
		if i%12==0 or game.state!="RUNNING" or crossed:observations.append(sample(i))
		if game.state!="RUNNING" or crossed:break
	var hits:Dictionary=game.career_hits.hits.duplicate(true)
	check(observations.size()>=2,"real solver samples recorded")
	check(game.tire.global_position.is_finite() and game.tire.linear_velocity.is_finite(),"finite genuine physical state")
	check(game.career_hits.launches==1,"exactly one legal launch, no automatic extra shot")
	check(game.career.progress.available_tires()==["child_bike"],"no fabricated entitlement before first 160m tile exit")
	for id in hits:
		var hit:Dictionary=hits[id]
		check(hit.speed_mps>=1.2 and hit.evidence_ns>0.0 and hit.launch==1,"physical credit %s"%id)
	var out:Dictionary={"source_sha":opts.source_sha,"arm":opts.arm,"broad_active":profile.broad_landforms_active,"near_active":profile.near_landforms_active,"x160_reached":crossed,"heading":opts.heading,"profile":str(game.world.regional_profile.get_script().resource_path) if game.world.regional_profile!=null else "compact","default_power_mps":initial_power,"launch_physics_tick":begin_tick,"physics_hz":Engine.physics_ticks_per_second,"start_position":vec(start),"observations":observations,"ledger":hits,"score":game.stage_score,"state":game.state,"save_before":initial_digest,"save_after":save_digest(),"checks":checks,"failures":failures}
	print("IRISH_BROAD_OPENING_TILE_ROUTE "+JSON.stringify(out))
	game.trace.close()
	Engine.time_scale=1.0
	quit(1 if failures>0 else 0)
