extends SceneTree
## QA-only extended natural run. The ordinary career receives just real READY
## control values and one Space release. No tire/terrain/score/water writes.
const CompositePolicy=preload("res://tests/irish_composite_qa_policy.gd")
const HEADINGS=[-25,0,25]
const PROGRESS="user://descent_career_v2.cfg"
const SETTINGS="user://tirechaos-settings.cfg"
const MAX_SOLVER_SECONDS:=75
const SAMPLE_TICKS:=12
var game:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func opts()->Dictionary:
	var d:Dictionary={"heading":0,"power":"default","arm":"positive","ramp_arm":"positive","yard_arm":"stock"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--extended-heading="):d.heading=a.trim_prefix("--extended-heading=").to_int()
		if a.begins_with("--extended-power="):d.power=a.trim_prefix("--extended-power=")
		if a.begins_with("--extended-arm="):d.arm=a.trim_prefix("--extended-arm=")
		if a.begins_with("--ramp-shoulder-arm="):d.ramp_arm=a.trim_prefix("--ramp-shoulder-arm=")
		if a.begins_with("--yard-mix-arm="):d.wildlife_arm=a.trim_prefix("--yard-mix-arm=")
	return d
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func save_digest()->String:return FileAccess.get_sha256(PROGRESS) if FileAccess.file_exists(PROGRESS) else "absent"
func sample(step:int)->Dictionary:
	var p:Vector3=game.tire.global_position
	var v:Vector3=game.tire.linear_velocity
	var w:Vector3=game.tire.angular_velocity
	var radius:float=game.effective_spec().radius
	var world:MountainWorld=game.world
	var h:=world.surface_fx_height(p.x,p.z)
	var profile_normal:=world.normal_at(p.x,p.z)
	var hit_ground:=false
	var hit_y:Variant=null
	var hit_normal:Variant=null
	var hit_grade:Variant=null
	var supported:bool=game.tire.get_colliding_bodies().has(world.surface)
	var horizontal:=Vector2(v.x,v.z)
	var direction:=Vector3.ZERO
	if horizontal.length()>.15:direction=Vector3(v.x,0,v.z).normalized()
	if p.is_finite() and v.is_finite():
		# Query actual physical ground collider, not authored height alone.
		# A prop hit above terrain or an absent ray is an honest missing row.
		var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.30,p-Vector3.UP*(radius+1.6),1,[game.tire.get_rid()])
		var ray:=world.get_world_3d().direct_space_state.intersect_ray(query)
		if not ray.is_empty() and ray.collider==world.surface:
			var n:Vector3=ray.normal
			if n.is_finite() and n.y>.01 and Vector3(ray.position).is_finite():
				hit_ground=true;hit_y=ray.position.y;hit_normal=v3(n)
				if direction.length_squared()>.9:hit_grade=-n.dot(direction)/n.y
	var site:=world.water_site_at(p.x,p.z)
	# Geographic water cell != actual wet tire. Preserve both separately.
	var water_height:Variant=world.water_surface_at(p.x,p.z) if site>=0 else null
	var clearance:Variant=p.y-float(hit_y)-radius if hit_ground else null
	return {"step":step,"solver_s":float(step)/Engine.physics_ticks_per_second,"game_s":game.time,
		"position":v3(p),"velocity":v3(v),"angular":v3(w),"speed_mps":v.length(),"horizontal_speed_mps":horizontal.length(),
		"state":game.state,"score":game.stage_score,"hit_count":game.career_hits.hits.size(),"path_m":game.total_path,
		"supported_body":supported,"physical_ground_ray":hit_ground,"physical_ground_y":hit_y,"physical_ground_normal":hit_normal,
		"physical_grade_along_travel":hit_grade,"physical_radius_clearance_m":clearance,"profile_ground_y":h,"profile_normal":v3(profile_normal),
		"surface":world.surface_kind(p.x,p.z),"water_cell":site,"water_level":water_height,"actual_in_water":game.in_water,
		"active_water_site":game.active_water_site,"water_entries":game.water_entries,"water_skips":game.water_skips,
		"cinematic_scale":Engine.time_scale,"outside_map":world.outside_map(p)}
func run()->void:
	var o:=opts()
	check(o.heading in HEADINGS and o.power in ["default","high"] and o.arm=="positive" and o.ramp_arm=="positive" and o.wildlife_arm in ["stock","positive","negative"],"predeclared route identity")
	check(OS.get_environment("IRISH_EXTENDED_QA_ISOLATED")=="1" and "irish-extended-qa" in OS.get_environment("XDG_DATA_HOME"),"actual isolated disposable profile")
	var before:=save_digest()
	check(before=="absent" and not FileAccess.file_exists(PROGRESS+".previous") and not FileAccess.file_exists("user://descent_scores.cfg") and not FileAccess.file_exists(SETTINGS),"fresh career and settings absent")
	if failures>0:quit(2);return
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 12:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.tire):
		check(false,"actual stage and physical tire failed to initialize");quit(2);return
	var profile:Variant=game.world.regional_profile
	check(game.next_gen_career and game.biome==0 and game.state=="READY" and profile is IrishRegionalTerrain and not profile is IrishMappedTerrain,"actual authored Ireland ordinary career READY")
	check(game.career.mode==0 and game.career.selected_id=="child_bike" and not game.career.progress.developer_sandbox and game.career.progress.available_tires()==["child_bike"],"actual clean first stage and only earned 360g child tire")
	check(is_zero_approx(game.aim) and is_zero_approx(game.aim_slider.value) and is_equal_approx(game.speed,12.) and is_equal_approx(game.power_slider.value,12.),"untouched real default 12m/s and zero aim")
	check(game.career_hits.hits.is_empty() and game.stage_score==0 and game.tire.freeze and game.launch_button.visible and not game.launch_button.disabled,"zero ledger, physical READY and visible real launch control")
	var rolling:bool=profile.rolling_meadows_active
	var composite:=CompositePolicy.receipt(game,"positive")
	check(bool(composite.valid),"actual full composite requested policy and world geometry")
	check(rolling and ExperimentalFeatures.runtime_requested(&"irish_starter_flat_cartons"),"actual common composite early rolling and flat packs")
	var yard_expected:bool=o.wildlife_arm=="positive"
	check(ExperimentalFeatures.runtime_requested(&"irish_starter_yard_mix_review")==yard_expected and ExperimentalFeatures.cli_decision(&"irish_starter_yard_mix_review")==(null if o.wildlife_arm=="stock" else yard_expected),"actual independent yard gameplay feature")
	var new_ids:Array[String]=[]
	for a in game.world.targets.get_children():
		if a is DescentTarget and a.target_id.begins_with("B0-STARTER-YARD-"):new_ids.append(a.target_id)
	new_ids.sort()
	check((new_ids.size()>=8 and new_ids.size()<=20) if yard_expected else new_ids.is_empty(),"actual added source yard bodies before legal launch")
	var actual_shoulder:bool=is_instance_valid(game.challenges.ramp) and game.challenges.ramp.has_meta("irish_starter_ramp_shoulders")
	check(ExperimentalFeatures.runtime_requested(&"irish_starter_ramp_shoulders")==(o.ramp_arm=="positive") and actual_shoulder==(o.ramp_arm=="positive"),"actual ramp policy and physical wing readback")
	var power_min:float=game.power_slider.min_value
	var power_max:float=game.power_slider.max_value
	if o.power=="high":
		check(power_max>12.,"ordinary visible high launch power selectable")
		if power_max<=12.:quit(2);return
		game.power_slider.value=power_max
	if o.heading!=0:game.aim_slider.value=float(o.heading)
	var chosen_power:float=game.speed
	check(is_equal_approx(chosen_power,game.power_slider.value) and chosen_power>=power_min and chosen_power<=power_max and is_equal_approx(rad_to_deg(game.aim),float(o.heading)),"actual permitted slider signals select route")
	var start:Vector3=game.tire.global_position
	var radius:float=game.effective_spec().radius
	var mass:float=game.tire.mass
	var key:=InputEventKey.new();key.pressed=true;key.keycode=KEY_SPACE
	game._unhandled_input(key)
	check(game.state=="RUNNING" and is_equal_approx(game.tire.linear_velocity.length(),chosen_power),"one ordinary Space release and actual launch velocity")
	if failures>0:quit(2);return
	var launch_tick:=Engine.get_physics_frames()
	var wall_start:=Time.get_ticks_msec()
	var observations:Array[Dictionary]=[sample(0)]
	var max_ticks:=MAX_SOLVER_SECONDS*Engine.physics_ticks_per_second
	var end_step:=0
	for i in range(1,max_ticks+1):
		await physics_frame
		end_step=i
		if i%SAMPLE_TICKS==0 or game.state!="RUNNING" or i==max_ticks:observations.append(sample(i))
		if game.state!="RUNNING":break
	check(observations.size()>=2 and game.career_hits.launches==1,"actual sampled route and exactly one launch; no restart")
	check(game.tire.global_position.is_finite() and game.tire.linear_velocity.is_finite() and game.tire.angular_velocity.is_finite(),"finite terminal physical state")
	check(not FileAccess.file_exists(SETTINGS),"route does not rewrite user settings")
	var hits:Dictionary=game.career_hits.hits.duplicate(true)
	for id in hits:
		var hit:Dictionary=hits[id]
		check(hit.speed_mps>=1.2 and hit.evidence_ns>0.0 and hit.launch==1,"real positive contact evidence "+String(id))
	var out:Dictionary={"schema":1,"actual_composite_policy":composite,"wildlife_arm":o.wildlife_arm,"actual_yard_ids":new_ids,"arm":o.arm,"ramp_arm":o.ramp_arm,"actual_shoulder":actual_shoulder,"heading":o.heading,"power":o.power,"chosen_power_mps":chosen_power,
		"power_min_mps":power_min,"power_max_mps":power_max,"rolling_active":rolling,"profile":str(profile.get_script().resource_path),
		"physics_hz":Engine.physics_ticks_per_second,"sample_ticks":SAMPLE_TICKS,"max_solver_seconds":MAX_SOLVER_SECONDS,
		"launch_physics_tick":launch_tick,"solver_steps":end_step,"runner_wall_s":float(Time.get_ticks_msec()-wall_start)/1000.,
		"start_position":v3(start),"radius_m":radius,"mass_kg":mass,"bounds":game.world.physical_bounds(),
		"observations":observations,"ledger":hits,"score":game.stage_score,"state":game.state,"save_before":before,"save_after":save_digest(),
		"checks":checks,"failures":failures}
	print("IRISH_EXTENDED_ROUTE "+JSON.stringify(out))
	game.trace.close()
	Engine.time_scale=1.0
	quit(1 if failures>0 else 0)
