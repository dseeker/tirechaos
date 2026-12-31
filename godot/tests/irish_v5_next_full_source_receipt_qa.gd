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
	var result:Dictionary={"heading":0,"expected_default_speed":12.0}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--first-run-heading="):result.heading=arg.trim_prefix("--first-run-heading=").to_int()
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
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 5:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.tire):
		check(false,"actual stage and physical tire failed to initialize");quit(1);return
	check(game.next_gen_career and game.biome==0 and game.state=="READY","actual fresh Ireland career ready")
	check(game.career.mode==0 and game.career.selected_id=="child_bike" and not game.career.progress.developer_sandbox,"actual clean child tire; no sandbox")
	check(game.career.progress.available_tires()==["child_bike"],"only genuinely earned starter")
	check(game.career_hits.hits.is_empty() and game.stage_score==0,"zero pre-launch hit ledger / score")
	check(is_equal_approx(game.speed,float(opts.expected_default_speed)) and is_equal_approx(game.power_slider.value,game.speed),"untouched real default 12m/s power control")
	check(is_zero_approx(game.aim) and is_zero_approx(game.aim_slider.value),"untouched zero-degree default aim control")
	check(game.launch_button.visible and not game.launch_button.disabled,"actual launch control visible and enabled")
	var w:MountainWorld=game.world
	var profile:IrishRegionalTerrain=w.regional_profile as IrishRegionalTerrain
	check(is_instance_valid(profile) and profile.rolling_meadows_active and profile.natural_banks_active and profile.pool_riffle_active,"actual pool/riffle physical tier active")
	check(profile.lower_brook_active,"actual canonical lower brook enabled with OPW dependency")
	var wetbed:bool=w.regional_landcover_art!=null and w.regional_landcover_art.wetbed_active
	check(wetbed and "wetbed" in w.ground_material.shader.resource_path,"actual wetbed shader bound to ground")
	var recipe:Dictionary=w.regional_landcover_art.wetbed_lower_recipe
	check(recipe.size()==9 and recipe.wetbed_lower_reach_a.size()==9 and recipe.wetbed_lower_reach_b.size()==9,"actual source nine canonical reaches bound")
	check(w.ground_material.get_shader_parameter("wetbed_lower_active")==true and w.ground_material.get_shader_parameter("wetbed_lower_reach_a")==recipe.wetbed_lower_reach_a,"actual canonical lower wetbed material parameters")
	var habitat:IrishLivingMeadow=w.regional_upland_landscape.living_meadow
	var grass:IrishOpenGrassAdapter=habitat.grass_renderer
	var grass_receipt:Dictionary=grass.snapshot() if is_instance_valid(grass) else {}
	check(bool(grass_receipt.get("source_ok",false)) and int(grass_receipt.get("submitted_blades",0))>0,"actual OpenGrass source and submitted blades")
	check(bool(grass_receipt.get("calibrated_art",false)) and bool(grass_receipt.get("calibrated_contact",false)),"actual grass art + pressure calibration active together")
	check(is_equal_approx(float(grass_receipt.get("actual_source_blade_height_m",0.0)),.09) and is_equal_approx(float(grass_receipt.get("actual_source_blade_width_m",0.0)),.0135),"actual wider shorter OpenGrass blade uniforms")
	check(w._irish_water_optics_active() and w.lake_materials.size()==4,"actual four optical water materials bound")
	for mat in w.lake_materials:
		check("optical" in mat.shader.resource_path,"actual optical shader %s"%mat.shader.resource_path)
	var ramp:StaticBody3D=game.challenges.ramp
	check(is_instance_valid(ramp) and ramp.has_meta("irish_ramp_earth_skin") and ramp.has_meta("irish_starter_ramp_shoulders"),"actual shared earth appearance on retained physical ramp shoulders")
	if is_instance_valid(ramp):
		var receipt:Dictionary=ramp.get_meta("irish_ramp_earth_skin",{})
		check(bool(receipt.get("visual_only",false)) and int(receipt.get("hidden_painted_bars",0))==6,"actual six painted bars hidden, no collider edits")
	var wildlife_ids:Array[String]=[]
	var wet_animals:=0
	for animal in w.wildlife:
		if String(animal.target_id).begins_with("B0-HABITAT-WILD-"):
			wildlife_ids.append(String(animal.target_id))
			if profile.meadow_water_site_at(animal.global_position.x,animal.global_position.z)>=0:wet_animals+=1
	check(wildlife_ids.size()==32 and wet_animals==0,"actual 32 new physical animals dry at READY")
	check(not w.irish_meadow_afternoon_active,"explicit afternoon OFF leaves old cloudy panorama")
	check(SkateCameraRig.handheld_enabled() and ExperimentalFeatures.runtime_requested(&"skate_standoff_review"),"actual handheld and standoff enabled")
	var opw_receipt:Dictionary=profile.opw_field_relief.diagnostics()
	check(profile.opw_field_relief_active and int(opw_receipt.get("count",0))==5 and int(opw_receipt.get("posts",0))==134000,"actual five exact source OPW field resources loaded")
	var broad:Dictionary=habitat.mosaic.broad.snapshot()
	check(bool(broad.get("source_ok",false)) and bool(broad.get("dense_corridors",false)) and int(broad.get("allocated_dense_corridor_roots",0))>=3000 and int(broad.get("allocated_dense_connected_roots",-1))==0,"actual mapped source replaces procedural roots with at least 3000 actual source corridor roots")
	var field:Dictionary=broad.get("field_patchwork",{})
	check(bool(field.get("source_ok",false)) and int(field.get("source_hedge_centers",0))==6951 and int(field.get("source_hedge_components",0))==74 and not bool(field.get("terrain_source_switch",true)),"actual real source mapped pattern, not a physical terrain replacement")
	check(int(field.get("actual_selected_roots",0))>0 and float(field.get("retained_eligible_root_fraction",0))>.60 and int(field.get("actual_selected_roots",0))==int(broad.get("allocated_dense_corridor_roots",0)),"actual CPU selected mapped hedgerow root population")
	check(profile.dingle_apron_active and profile.dingle_apron_field.source_sha=="fa4d80fd0acdd8b0db75038909ac3d88e01b69aa3133bf3cbdaf1489aeee3ffa","actual terrain profile loads full Dingle real source")
	var art:RegionalLandcoverArt=w.regional_landcover_art
	check(art.field_material_active and art.field_material_source=="mapped_wicklow_actual" and "irish_field_wetbed" in w.ground_material.shader.resource_path,"actual mapped terrain material bound with canonical wetbed")
	check(art.field_material_stats.size()==2,"actual independently sampled broad and opening field atlas")
	for k in art.field_material_stats:
		var r:Dictionary=art.field_material_stats[k]
		check(int(r.get("grass",0))>0 and int(r.get("dirt_protected",0))>0 and int(r.get("wet_protected",0))>0 and int(r.get("grazed",0))+int(r.get("rough",0))+int(r.get("lush",0))>0,"actual source atlas terrestrial variety and protected water/dirt "+k)
	print("IRISH_V5_NEXT_SOURCE_READY "+JSON.stringify({"mapped":field,"field_material":art.field_material_source,"atlas":art.field_material_stats,"dingle_source":profile.dingle_apron_field.source_sha,"dingle":profile.dingle_apron_active}))
	var wood:=w.get_node_or_null("IrishPhysicalWoodlandCorridors") as IrishPhysicalWoodlandCorridors
	var wood_receipt:Dictionary=wood.snapshot() if is_instance_valid(wood) else {}
	check(bool(wood_receipt.get("source_ok",false)) and int(wood_receipt.get("registered",0))>0,"actual physically registered mature source woodland")
	check(not ExperimentalFeatures.runtime_requested(&"impact_physics_clock_review"),"unqualified deterministic clock explicitly OFF")
	print("IRISH_V4_ACTUAL "+JSON.stringify({"opw":opw_receipt,"dense":broad,"woodland":wood_receipt}))
	print("IRISH_V3_READY "+JSON.stringify({"pool":profile.pool_riffle_active,"natural_banks":profile.natural_banks_active,"wetbed":wetbed,"ground_shader":w.ground_material.shader.resource_path,"grass":grass_receipt,"wildlife_ids":wildlife_ids,"wet_animals":wet_animals,"afternoon":w.irish_meadow_afternoon_active}))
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
	var skate_samples:=0
	var skate_safe:=true
	var ordinary_range:float=game.camera.skate.handheld_ordinary_range_m
	for row in observations:
		var rig:Dictionary=row.director.get("skate",{})
		if bool(rig.get("handheld",false)):
			skate_samples+=1
			skate_safe=skate_safe and bool(rig.get("camera_sphere_clear",false)) and bool(rig.get("ground_envelope_clear",false))
	check(skate_samples>0 and skate_safe and is_equal_approx(ordinary_range,2.35),"actual ongoing handheld, fixed 2.35m mount, sampled ground safety")
	print("IRISH_V3_LIVE "+JSON.stringify({"skate_samples":skate_samples,"safe":skate_safe,"ordinary_mount_m":ordinary_range,"grass":grass.snapshot()}))
	var out:Dictionary={"heading":opts.heading,"profile":str(game.world.regional_profile.get_script().resource_path) if game.world.regional_profile!=null else "compact","default_power_mps":initial_power,"launch_physics_tick":begin_tick,"physics_hz":Engine.physics_ticks_per_second,"start_position":vec(start),"observations":observations,"ledger":hits,"score":game.stage_score,"state":game.state,"save_before":initial_digest,"save_after":save_digest(),"checks":checks,"failures":failures}
	print("IRISH_FIRST_RUN_ROUTE "+JSON.stringify(out))
	game.trace.close()
	Engine.time_scale=1.0
	quit(1 if failures>0 else 0)
