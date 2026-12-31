extends SceneTree
## Independent first-session route. Launch real career using visible stock control signals.
## Never inject position/velocity/targets/score/entitlements or call collision handlers.
const CompositePolicy=preload("res://tests/irish_v4_route_policy.gd")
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
	var result:Dictionary={"heading":0,"expected_default_speed":12.0,"flat_matrix_arm":"local"}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--first-run-heading="):result.heading=arg.trim_prefix("--first-run-heading=").to_int()
		if arg.begins_with("--flat-matrix-arm="):result.flat_matrix_arm=arg.trim_prefix("--flat-matrix-arm=")
	return result

func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func save_digest()->String:
	return FileAccess.get_sha256(PROGRESS) if FileAccess.file_exists(PROGRESS) else "absent"
func sample(step:int)->Dictionary:
	var v:Vector3=game.tire.linear_velocity
	var p:Vector3=game.tire.global_position
	var world:MountainWorld=game.world
	var radius:float=game.effective_spec().radius
	var supported:bool=game.tire.get_colliding_bodies().has(world.surface)
	var direction:=Vector3(v.x,0,v.z).normalized()
	var grade:Variant=null;var physical_normal:Variant=null
	if p.is_finite() and v.is_finite():
		var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.30,p-Vector3.UP*(radius+1.6),1,[game.tire.get_rid()])
		var ray:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(query)
		if not ray.is_empty() and ray.collider==world.surface:
			var n:Vector3=ray.normal
			if n.is_finite() and n.y>.01:
				physical_normal=vec(n)
				if direction.length_squared()>.9:grade=-n.dot(direction)/n.y
	var director:Dictionary=game.camera.director_snapshot()
	var rig:Dictionary=director.get("skate",{})
	return {"angular":vec(game.tire.angular_velocity),"path_m":game.total_path,"supported_body":supported,"physical_ground_normal":physical_normal,"physical_grade_along_travel":grade,"skate_handheld":bool(rig.get("handheld",false)),"camera_sphere_clear":rig.get("camera_sphere_clear",null),"ground_envelope_clear":rig.get("ground_envelope_clear",null),"step":step,"solver_s":float(step)/Engine.physics_ticks_per_second,"game_s":game.time,"position":vec(game.tire.global_position),"velocity":vec(v),"speed_mps":v.length(),"hit_count":game.career_hits.hits.size(),"score":game.stage_score,"state":game.state,"director":director,"scale":Engine.time_scale}

func run()->void:
	var opts:=options()
	check(int(opts.heading) in HEADINGS,"one predeclared heading")
	var initial_digest:=save_digest()
	check(initial_digest=="absent","isolated fresh profile; no preexisting career file")
	check(not FileAccess.file_exists("user://descent_career_v2.cfg.previous"),"no recovered profile")
	check(not FileAccess.file_exists("user://descent_scores.cfg"),"no legacy entitlement profile")
	if opts.flat_matrix_arm!="local":
		check(opts.flat_matrix_arm in ["stock","positive","negative","no_wood"] and "irish-flat-first-qa" in OS.get_environment("XDG_DATA_HOME") and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"explicit isolated flat matrix arm and no saved settings")
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 5:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.tire):
		check(false,"actual stage and physical tire failed to initialize");quit(1);return
	check(game.next_gen_career and game.biome==0 and game.state=="READY","actual fresh Ireland career ready")
	var composite:=CompositePolicy.receipt(game,opts.flat_matrix_arm)
	check(bool(composite.valid),"actual full composite requested policy and world geometry")
	var p:Variant=game.world.regional_profile
	var policy:Dictionary={"actual_rolling":p.rolling_meadows_active if p is IrishRegionalTerrain else false,"actual_flat":ExperimentalFeatures.runtime_requested(&"irish_starter_flat_cartons"),"rolling_cli":ExperimentalFeatures.cli_decision(&"irish_rolling_meadows"),"flat_cli":ExperimentalFeatures.cli_decision(&"irish_starter_flat_cartons")}
	if opts.flat_matrix_arm!="local":
		var expect:bool=opts.flat_matrix_arm in ["positive","no_wood"]
		check(policy.actual_rolling==expect and policy.actual_flat==expect and (policy.rolling_cli==null and policy.flat_cli==null if opts.flat_matrix_arm=="stock" else policy.rolling_cli==expect and policy.flat_cli==expect),"actual flat-and-rolling startup policy")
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
	var frames:=10*Engine.physics_ticks_per_second
	var observations:Array[Dictionary]=[sample(0)]
	for i in range(1,frames+1):
		await physics_frame
		if i%12==0 or game.state!="RUNNING":observations.append(sample(i))
		if game.state!="RUNNING":break
	var hits:Dictionary=game.career_hits.hits.duplicate(true)
	check(observations.size()>=2,"real solver samples recorded")
	var actual_handheld:=0;var actual_unsafe:=0
	for row in observations:
		if int(row.step)==0 or not bool(row.skate_handheld):continue
		actual_handheld+=1
		if not bool(row.camera_sphere_clear) or not bool(row.ground_envelope_clear):actual_unsafe+=1
	check(actual_unsafe==0 and actual_handheld>0,"actual handheld camera sphere and ground envelope safe on all observed handheld samples")
	if opts.flat_matrix_arm=="positive" and int(opts.heading)==0:check(observations.size()==101 and actual_handheld==100,"actual 100 default Skate solver samples safe")
	check(game.tire.global_position.is_finite() and game.tire.linear_velocity.is_finite(),"finite genuine physical state")
	check(game.career_hits.launches==1,"exactly one legal launch, no automatic extra shot")
	check(game.career.progress.available_tires()==["child_bike"],"no fabricated entitlement")
	for id in hits:
		var hit:Dictionary=hits[id]
		check(hit.speed_mps>=1.2 and hit.evidence_ns>0.0 and hit.launch==1,"physical credit %s"%id)
	if opts.flat_matrix_arm!="local":check(not FileAccess.file_exists("user://tirechaos-settings.cfg"),"route does not rewrite settings")
	var out:Dictionary={"flat_matrix_arm":opts.flat_matrix_arm,"actual_flat_matrix_policy":policy,"actual_composite_policy":composite,"heading":opts.heading,"profile":str(game.world.regional_profile.get_script().resource_path) if game.world.regional_profile!=null else "compact","default_power_mps":initial_power,"launch_physics_tick":begin_tick,"physics_hz":Engine.physics_ticks_per_second,"start_position":vec(start),"observations":observations,"ledger":hits,"score":game.stage_score,"state":game.state,"save_before":initial_digest,"save_after":save_digest(),"actual_handheld_samples":actual_handheld,"actual_unsafe_handheld_samples":actual_unsafe,"checks":checks,"failures":failures}
	print("IRISH_FIRST_RUN_ROUTE "+JSON.stringify(out))
	game.trace.close()
	Engine.time_scale=1.0
	quit(1 if failures>0 else 0)
