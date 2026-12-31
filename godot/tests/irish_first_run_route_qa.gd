extends SceneTree
## Independent first-session route. Launch real career using visible stock control signals.
## Never inject position/velocity/targets/score/entitlements or call collision handlers.
const HEADINGS=[-45,-25,-10,0,10,25,45]
const PROGRESS="user://descent_career_v2.cfg"
const SETTINGS="user://tirechaos-settings.cfg"
const QA_FEATURES:Array[StringName]=[&"irish_starter_terrain_review",&"irish_yielding_props_review",&"irish_starter_playfield",&"first_career_impact_feedback"]
var game:Node3D
var failures:=0
var checks:=0

func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func options()->Dictionary:
	var result:Dictionary={"heading":0,"expected_default_speed":12.0,"arm":"local"}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--first-run-heading="):result.heading=arg.trim_prefix("--first-run-heading=").to_int()
		if arg.begins_with("--first-run-arm="):result.arm=arg.trim_prefix("--first-run-arm=")
	return result

func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func save_digest()->String:
	return FileAccess.get_sha256(PROGRESS) if FileAccess.file_exists(PROGRESS) else "absent"
func sample(step:int)->Dictionary:
	var v:Vector3=game.tire.linear_velocity
	return {"step":step,"solver_s":float(step)/Engine.physics_ticks_per_second,"game_s":game.time,"position":vec(game.tire.global_position),"velocity":vec(v),"speed_mps":v.length(),"hit_count":game.career_hits.hits.size(),"score":game.stage_score,"state":game.state,"director":game.camera.director_snapshot(),"scale":Engine.time_scale}

func run()->void:
	var opts:=options()
	check(int(opts.heading) in HEADINGS,"one predeclared heading")
	var initial_digest:=save_digest()
	check(initial_digest=="absent","isolated fresh profile; no preexisting career file")
	check(not FileAccess.file_exists("user://descent_career_v2.cfg.previous"),"no recovered profile")
	check(not FileAccess.file_exists("user://descent_scores.cfg"),"no legacy entitlement profile")
	var policy:Dictionary={}
	if opts.arm!="local":
		check(opts.arm in ["stock","positive","negative"] and OS.get_environment("XDG_DATA_HOME").contains("irish-first-run-qa-"),"explicit hosted QA arm and disposable profile")
		check(not FileAccess.file_exists(SETTINGS),"actual fresh settings file absent")
		var player:=root.get_node("PlayerSettings")
		var saved:Dictionary=player.experimental_values
		var expect:bool=opts.arm=="positive"
		for id in QA_FEATURES:
			var info:=ExperimentalFeatures.status(id,saved)
			var decision:Variant=ExperimentalFeatures.cli_decision(id)
			policy[String(id)]={"actual_status":info,"actual_cli_decision":decision}
			check(not info.is_empty() and info.available and not info.default_on and not info.saved and info.runtime_effective==expect and info.session_requested==expect and info.cli_locked==(opts.arm!="stock") and (decision==null if opts.arm=="stock" else decision==expect),"actual startup policy "+String(id))
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 5:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.tire):
		check(false,"actual stage and physical tire failed to initialize");quit(1);return
	check(game.next_gen_career and game.biome==0 and game.state=="READY","actual fresh Ireland career ready")
	var hard_policy:Dictionary={"actual_active":IrishStarterHardClearance.active(game.world),"positive_present":IrishStarterHardClearance.FLAG in OS.get_cmdline_user_args(),"negative_present":IrishStarterHardClearance.NEGATIVE in OS.get_cmdline_user_args()}
	if opts.arm!="local":
		check(hard_policy.actual_active==(opts.arm=="positive") and hard_policy.positive_present==(opts.arm!="stock") and hard_policy.negative_present==(opts.arm=="negative"),"actual independent hard-clearance startup policy")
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
	check(game.tire.global_position.is_finite() and game.tire.linear_velocity.is_finite(),"finite genuine physical state")
	check(game.career_hits.launches==1,"exactly one legal launch, no automatic extra shot")
	check(game.career.progress.available_tires()==["child_bike"],"no fabricated entitlement")
	for id in hits:
		var hit:Dictionary=hits[id]
		check(hit.speed_mps>=1.2 and hit.evidence_ns>0.0 and hit.launch==1,"physical credit %s"%id)
	if opts.arm!="local":check(not FileAccess.file_exists(SETTINGS),"actual unrelated game route does not write settings")
	var out:Dictionary={"qa_arm":opts.arm,"actual_feature_policy":policy,"actual_hard_policy":hard_policy,"heading":opts.heading,"profile":str(game.world.regional_profile.get_script().resource_path) if game.world.regional_profile!=null else "compact","default_power_mps":initial_power,"launch_physics_tick":begin_tick,"physics_hz":Engine.physics_ticks_per_second,"start_position":vec(start),"observations":observations,"ledger":hits,"score":game.stage_score,"state":game.state,"save_before":initial_digest,"save_after":save_digest(),"checks":checks,"failures":failures}
	print("IRISH_FIRST_RUN_ROUTE "+JSON.stringify(out))
	game.trace.close()
	Engine.time_scale=1.0
	quit(1 if failures>0 else 0)
