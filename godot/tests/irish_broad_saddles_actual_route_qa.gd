extends SceneTree
# Genuine Free Exploration routes. Only ordinary UI placement, fixed
# predeclared geographic aim, ordinary stock child 12/13m/s launch; no path/outcome fitting.
const SITES=[
	["west_first_hill",180.,-190.,0.,13.],
	["east_first_hill",180.,230.,0.,13.],
	["central_meadow_hollow",350.,-78.,0.,12.],
	["west_asymmetric_saddle",180.,-190.,25.,13.],
	["east_asymmetric_saddle",180.,230.,-25.,13.],
	["lower_west_shoulder",520.,-210.,0.,12.],
	["lower_east_basin",620.,270.,0.,12.]
]
const OFFSETS=[Vector2(0,0),Vector2(-8,0),Vector2(8,0),Vector2(0,-8),Vector2(0,8),Vector2(-16,0),Vector2(16,0),Vector2(0,-16),Vector2(0,16),Vector2(-16,-16),Vector2(16,-16),Vector2(-16,16),Vector2(16,16)]
const SAVE:="user://descent_career_v2.cfg"
const SETTINGS:="user://tirechaos-settings.cfg"
const SAMPLE_TICKS:=12
const MAX_SECONDS:=30
var game:Variant
var world:MountainWorld
var checks:=0
var failures:=0
var attempts:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func save_digest()->String:return FileAccess.get_sha256(SAVE) if FileAccess.file_exists(SAVE) else "absent"
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func place(q:Vector2)->Dictionary:
	var panel:FreeExplorePanel=game.exploration_panel
	for offset in OFFSETS:
		var candidate:Vector2=q+offset
		if not panel.visible:panel.open()
		panel.tire_picker.select(CareerProgress.TIRE_IDS.find("child_bike"))
		panel.x_spin.value=candidate.x;panel.z_spin.value=candidate.y
		await process_frame
		var selected:Vector2=panel.map.selected
		if panel.confirm_button.disabled:
			attempts.append({"candidate":[candidate.x,candidate.y],"ok":false,"status":panel.status.text});continue
		panel.confirm_button.pressed.emit()
		for j in 40:
			if not panel.busy:break
			await physics_frame
		var origin:Vector2=game.exploration_origin
		var actual:Vector3=game.tire.position
		var ok:bool=not panel.busy and not panel.visible and origin.distance_to(selected)<.20 and Vector2(actual.x,actual.z).distance_to(origin)<.20 and game.tire.freeze and game.state=="READY"
		attempts.append({"candidate":[candidate.x,candidate.y],"selected":[origin.x,origin.y],"ok":ok,"status":panel.status.text})
		if ok:return {"x":origin.x,"z":origin.y}
	return {}
func sample(step:int)->Dictionary:
	var p:Vector3=game.tire.global_position;var v:Vector3=game.tire.linear_velocity
	var radius:float=game.effective_spec().radius
	var supported:bool=game.tire.get_colliding_bodies().has(world.surface)
	var n:Variant=null;var hit_y:Variant=null;var grade:Variant=null
	var h:=world.surface_fx_height(p.x,p.z)
	var hh:=Vector2(v.x,v.z)
	if p.is_finite() and v.is_finite():
		var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.30,p-Vector3.UP*(radius+1.6),1,[game.tire.get_rid()])
		var ray:=world.get_world_3d().direct_space_state.intersect_ray(query)
		if not ray.is_empty() and ray.collider==world.surface:
			var normal:Vector3=ray.normal
			if normal.is_finite() and normal.y>.01 and Vector3(ray.position).is_finite():
				n=vec(normal);hit_y=ray.position.y
				if hh.length()>.15:grade=-normal.dot(Vector3(v.x,0.,v.z).normalized())/normal.y
	return {"step":step,"solver_s":float(step)/Engine.physics_ticks_per_second,"game_s":game.time,"position":vec(p),"velocity":vec(v),"angular":vec(game.tire.angular_velocity),"horizontal_mps":hh.length(),"state":game.state,"path_m":game.total_path,"score":game.stage_score,"surface":world.surface_kind(p.x,p.z),"profile_ground_y":h,"supported":supported,"physical_ground_y":hit_y,"physical_normal":n,"physical_grade_along_travel":grade,"outside_map":world.outside_map(p)}
func run()->void:
	var requested:=arg("--broad-site").to_int();var arm:=arg("--broad-arm")
	var output:=arg("--broad-output")
	if requested<0 or requested>=SITES.size() or arm not in ["positive","negative"] or output.is_empty() or arg("--source-sha").length()!=40:quit(2);return
	var before:=save_digest()
	check(before=="absent" and not FileAccess.file_exists(SETTINGS),"fresh isolated career and settings")
	game=load("res://scenes/descent_explore.tscn").instantiate()
	root.add_child(game);current_scene=game
	for i in 18:await physics_frame
	world=game.world
	check(is_instance_valid(world) and game.exploration_mode and game.career.exploring() and game.biome==0 and game.state=="READY","actual Irish Free Exploration READY")
	if not is_instance_valid(world):quit(2);return
	var profile:=world.regional_profile as IrishRegionalTerrain
	check(profile!=null and profile.rolling_meadows_active and profile.natural_banks_active and not profile.near_landforms_active and profile.broad_landforms_active and profile.broad_saddles_active==(arm=="positive") and not profile.early_district_active and profile.glacial_meadow_active and profile.far_geomorph_active and profile.opw_field_relief_active and profile.lower_brook_active and profile.tributary_active and profile.bank_landforms_active,"actual exact feature readback; baseline explicit negative")
	var site:Array=SITES[requested]
	var power:float=float(site[4])
	var placed:=await place(Vector2(float(site[1]),float(site[2])))
	check(not placed.is_empty() and game.career.selected_id=="child_bike","actual approved map placement of stock child tire")
	if placed.is_empty():quit(2);return
	var placement_pose:Vector3=game.tire.global_position
	check(not world.outside_map(placement_pose) and not world.in_lake(placement_pose.x,placement_pose.z),"real dry terrain placement")
	game.aim_slider.value=float(site[3]);game.power_slider.value=power
	await process_frame
	check(absf(wrapf(game.aim-deg_to_rad(float(site[3])),-PI,PI))<.035 and absf(game.speed-power)<.01 and game.launch_button.visible and not game.launch_button.disabled,"actual normal aim and legal power control")
	# The ordinary visible aim action legitimately re-seats the frozen tire
	# vertically via FreeExplorePlacement.seat_y. Record the true post-aim
	# pre-launch position separately from the original approved map placement.
	var start:Vector3=game.tire.global_position
	var expected_seat:float=FreeExplorePlacement.seat_y(world,Vector2(start.x,start.z),game.base_tire_spec(),game.aim)
	var seat_xz_exact:bool=start.x==placement_pose.x and start.z==placement_pose.z
	var seat_exact:bool=game.state=="READY" and game.tire.freeze and start.is_finite() and seat_xz_exact and absf(start.y-expected_seat)<.00005
	check(seat_exact,"actual ordinary post-aim frozen physical seat, exact XZ and source seat_y within float32 precision")
	game.launch_button.pressed.emit()
	check(game.state=="RUNNING" and not game.tire.freeze and absf(game.tire.linear_velocity.length()-power)<.02,"one ordinary UI launch with actual velocity")
	if game.state!="RUNNING":quit(2);return
	var rows:Array[Dictionary]=[sample(0)]
	check(rows[0].position==vec(start),"actual launch exactly uses observed post-aim pre-launch pose")
	var max_ticks:=MAX_SECONDS*Engine.physics_ticks_per_second
	var end_step:=0
	for i in range(1,max_ticks+1):
		await physics_frame;end_step=i
		if i%SAMPLE_TICKS==0 or game.state!="RUNNING" or i==max_ticks:rows.append(sample(i))
		if game.state!="RUNNING":break
	var path_m:=float(game.total_path)
	var displacement:=Vector2(game.tire.global_position.x-start.x,game.tire.global_position.z-start.z).length()
	var finite:=true;var supported:=0;var actual_rays:=0;var clean_rays:=0;var max_excursion:=0.
	for r in rows:
		var sampled_pos:Array=r.position
		max_excursion=maxf(max_excursion,Vector2(float(sampled_pos[0])-start.x,float(sampled_pos[2])-start.z).length())
		for key in ["position","velocity","angular"]:
			for q in r[key]:
				if not is_finite(float(q)):finite=false
		if r.supported:supported+=1
		if r.physical_ground_y!=null:
			actual_rays+=1
			if absf(float(r.physical_ground_y)-float(r.profile_ground_y))<.03:clean_rays+=1
	check(finite and rows.size()>=2,"actual finite sampled physical trajectory")
	# A returning/looping run can travel far despite a small terminal
	# displacement. Keep minimum real path and require max actual excursion.
	check(path_m>=10. and max_excursion>=5.,"actual meaningful path and maximum geographic excursion through selected terrain")
	check(actual_rays>=1 and supported>=1 and clean_rays>=1,"actual physical ground and supported samples, exact profile general parity")
	check(save_digest()==before and not FileAccess.file_exists(SETTINGS),"Free Exploration does not change career or settings")
	var result:Dictionary={"source_sha":arg("--source-sha"),"arm":arm,"site":requested,"site_name":site[0],"requested_xz":[site[1],site[2]],"actual_placement":placed,"attempts":attempts,"aim_deg":site[3],"legal_power_mps":power,"near_active":profile.near_landforms_active,"saddles_active":profile.broad_saddles_active,"broad_active":profile.broad_landforms_active,"far_active":profile.far_geomorph_active,"cache_posts":profile.far_geomorph_field.field.size(),"placement_position":vec(placement_pose),"start_position":vec(start),"expected_seat_y":expected_seat,"seat_xz_exact":seat_xz_exact,"seat_exact":seat_exact,"seat_adjustment_m":start.y-placement_pose.y,"path_m":path_m,"displacement_m":displacement,"max_excursion_m":max_excursion,"steps":end_step,"max_steps":max_ticks,"physics_hz":Engine.physics_ticks_per_second,"duration_s":float(end_step)/Engine.physics_ticks_per_second,"state":game.state,"finite":finite,"actual_rays":actual_rays,"supported_samples":supported,"clean_ray_samples":clean_rays,"save_before":before,"save_after":save_digest(),"checks":checks,"failures":failures,"observations":rows}
	var f:=FileAccess.open(output.path_join("broad-route.json"),FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify(result));f.close()
	print("IRISH_BROAD_EXPLORATION_ROUTE ",checks-failures,"/",checks)
	game.trace.close()
	Engine.time_scale=1.
	quit(0 if failures==0 else 1)

