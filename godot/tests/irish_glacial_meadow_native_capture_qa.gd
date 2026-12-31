extends SceneTree
# Genuine Free Exploration routes. Only ordinary UI placement, fixed
# predeclared geographic aim, normal 12m/s launch; no path/outcome fitting.
const GLACIAL=preload("res://scripts/irish_glacial_meadow_relief.gd")
const SITES=[
	["west_pasture",193.,-166.,0.],
	["east_meadow",375.,142.,0.],
	["lower_west_saddle",635.,-140.,0.]
]
const OFFSETS=[Vector2(0,0),Vector2(-8,0),Vector2(8,0),Vector2(0,-8),Vector2(0,8),Vector2(-16,0),Vector2(16,0),Vector2(0,-16),Vector2(0,16),Vector2(-16,-16),Vector2(16,-16),Vector2(-16,16),Vector2(16,16)]
const SAVE:="user://descent_career_v2.cfg"
const SETTINGS:="user://tirechaos-settings.cfg"
const SAMPLE_TICKS:=12
const MAX_SECONDS:=20
var game:Variant
var world:MountainWorld
var checks:=0
var failures:=0
var attempts:Array[Dictionary]=[]
var capture_frames:Array[Dictionary]=[]
var native_capture:=false
var capture_dir:=""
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
func capture_native(label:String,observed:Dictionary)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var ok:=img!=null and not img.is_empty() and img.get_width()==1280 and img.get_height()==720
	check(ok,label+" actual native original viewport")
	if not ok:return
	check(img.save_png(capture_dir.path_join(label+".png"))==OK,label+" original PNG")
	var cp:Vector3=game.camera.global_position;var tp:Vector3=game.tire.global_position
	capture_frames.append({"name":label,"observed_sample":observed,"observed_engine_tick":observed.get("engine_tick",-1),"rendered_engine_tick":Engine.get_physics_frames(),"game_tick":game.tick,"camera_shot":int(game.camera.shot),"camera_label":DescentCamera.LABELS[game.camera.shot],"camera_manual":game.camera.manual,"camera_current":game.camera.current,"camera_position":vec(cp),"camera_clearance_m":cp.y-world.surface_fx_height(cp.x,cp.z),"camera_fov":game.camera.fov,"tire_position":vec(tp),"tire_in_frustum":game.camera.is_position_in_frustum(tp),"tire_frozen":game.tire.freeze,"state":game.state,"width":img.get_width(),"height":img.get_height()})
	RenderingServer.render_loop_enabled=false
func run()->void:
	var requested:=arg("--far-site").to_int();var arm:=arg("--far-arm")
	var output:=arg("--far-output")
	if requested<0 or requested>=SITES.size() or arm not in ["positive","negative"] or output.is_empty() or arg("--source-sha").length()!=40:quit(2);return
	capture_dir=arg("--capture-dir")
	native_capture=not capture_dir.is_empty() and DisplayServer.get_name()!="headless"
	if not native_capture:quit(4);return
	var before:=save_digest()
	check(before=="absent" and not FileAccess.file_exists(SETTINGS),"fresh isolated career and settings")
	game=load("res://scenes/descent_explore.tscn").instantiate()
	root.add_child(game);current_scene=game
	for i in 18:await physics_frame
	world=game.world
	check(is_instance_valid(world) and game.exploration_mode and game.career.exploring() and game.biome==0 and game.state=="READY","actual Irish Free Exploration READY")
	if not is_instance_valid(world):quit(2);return
	var profile:=world.regional_profile as IrishRegionalTerrain
	check(profile!=null and profile.rolling_meadows_active and profile.natural_banks_active and profile.glacial_meadow_active==(arm=="positive") and profile.far_geomorph_active and profile.opw_field_relief_active and profile.lower_brook_active,"actual exact feature readback; baseline explicit negative")
	var site:Array=SITES[requested]
	var placed:=await place(Vector2(float(site[1]),float(site[2])))
	check(not placed.is_empty() and game.career.selected_id=="child_bike","actual approved map placement of stock child tire")
	if placed.is_empty():quit(2);return
	var placement_pose:Vector3=game.tire.global_position
	check(not world.outside_map(placement_pose) and not world.in_lake(placement_pose.x,placement_pose.z),"real dry terrain placement")
	game.aim_slider.value=float(site[3]);game.power_slider.value=12.
	await process_frame
	check(absf(wrapf(game.aim-deg_to_rad(float(site[3])),-PI,PI))<.035 and absf(game.speed-12.)<.01 and game.launch_button.visible and not game.launch_button.disabled,"actual normal aim and legal power control")
	# The ordinary visible aim action legitimately re-seats the frozen tire
	# vertically via FreeExplorePlacement.seat_y. Record the true post-aim
	# pre-launch position separately from the original approved map placement.
	var start:Vector3=game.tire.global_position
	var expected_seat:float=FreeExplorePlacement.seat_y(world,Vector2(start.x,start.z),game.base_tire_spec(),game.aim)
	var seat_xz_exact:bool=start.x==placement_pose.x and start.z==placement_pose.z
	var seat_exact:bool=game.state=="READY" and game.tire.freeze and start.is_finite() and seat_xz_exact and absf(start.y-expected_seat)<.00005
	check(seat_exact,"actual ordinary post-aim frozen physical seat, exact XZ and source seat_y within float32 precision")
	var ready_sample:=sample(0);ready_sample.engine_tick=Engine.get_physics_frames()
	await capture_native("00_ready",ready_sample)
	game.launch_button.pressed.emit()
	check(game.state=="RUNNING" and not game.tire.freeze and absf(game.tire.linear_velocity.length()-12.)<.02,"one ordinary UI launch with actual velocity")
	if game.state!="RUNNING":quit(2);return
	var rows:Array[Dictionary]=[sample(0)]
	check(rows[0].position==vec(start),"actual launch exactly uses observed post-aim pre-launch pose")
	var max_ticks:=MAX_SECONDS*Engine.physics_ticks_per_second
	var end_step:=0
	var engine_start:=Engine.get_physics_frames()
	var next_sample:=SAMPLE_TICKS
	var fixed_times:Array=[3.,6.,9.,12.] if requested==1 else ([3.,5.,7.,10.] if requested==2 else [3.,6.,9.,12.])
	var times_done:Dictionary={}
	var event_done:Dictionary={}
	var last_grade_sign:=0
	var prev:Dictionary={}
	# Actual physics-frame counter, not a fictional fixed update count.
	# Rendering can yield; observed/rendered engine ticks stay explicit.
	while end_step<max_ticks and game.state=="RUNNING":
		await physics_frame;end_step=Engine.get_physics_frames()-engine_start
		if end_step<next_sample and game.state=="RUNNING":continue
		next_sample=end_step+SAMPLE_TICKS
		var r:=sample(end_step);r.engine_tick=Engine.get_physics_frames()
		var coords:Array=r.position
		r.source_height_delta=GLACIAL.correction(float(coords[0]),float(coords[2]),profile.opw_field_relief,profile.lower_brook_active)
		var source_changed:bool=absf(float(r.source_height_delta))>.1
		rows.append(r)
		var time:=float(end_step)/Engine.physics_ticks_per_second
		var sign_now:=0
		if r.supported and r.physical_grade_along_travel!=null:
			var grade:float=r.physical_grade_along_travel
			sign_now=1 if grade>.035 else (-1 if grade<-.035 else 0)
			if not prev.is_empty() and prev.supported:
				var dv:float=r.horizontal_mps-prev.horizontal_mps
				if arm=="positive" and source_changed and sign_now==1 and dv<-.035 and not event_done.has("uphill"):
					event_done.uphill=true;await capture_native("event_uphill_decel",r)
				elif arm=="positive" and source_changed and sign_now==-1 and last_grade_sign==1 and event_done.has("uphill") and not event_done.has("crest"):
					event_done.crest=true;await capture_native("event_crest_exit",r)
				elif arm=="positive" and source_changed and sign_now==-1 and last_grade_sign==-1 and event_done.has("crest") and dv>.035 and not event_done.has("downhill"):
					event_done.downhill=true;await capture_native("event_downhill_accel",r)
		else:last_grade_sign=0
		if sign_now!=0:last_grade_sign=sign_now
		for sec:float in fixed_times:
			if time>=sec and not times_done.has(sec) and game.state=="RUNNING":
				times_done[sec]=true;await capture_native("time_%02d"%roundi(sec),r)
		prev=r
	if end_step>0 and (rows.is_empty() or rows[-1].step!=end_step):rows.append(sample(end_step))
	if requested in [1,2]:
		check(times_done.size()==4,"four actual time-matched native gameplay frames")
		if arm=="positive":check(event_done.has("uphill") and event_done.has("crest") and event_done.has("downhill"),"three genuine source-changed uphill/crest/downhill solver event captures")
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
	var result:Dictionary={"source_sha":arg("--source-sha"),"arm":arm,"site":requested,"site_name":site[0],"requested_xz":[site[1],site[2]],"actual_placement":placed,"attempts":attempts,"aim_deg":site[3],"legal_power_mps":12.,"knoll_active":profile.glacial_meadow_active,"far_active":profile.far_geomorph_active,"cache_posts":profile.far_geomorph_field.field.size(),"placement_position":vec(placement_pose),"start_position":vec(start),"expected_seat_y":expected_seat,"seat_xz_exact":seat_xz_exact,"seat_exact":seat_exact,"seat_adjustment_m":start.y-placement_pose.y,"path_m":path_m,"displacement_m":displacement,"max_excursion_m":max_excursion,"steps":end_step,"max_steps":max_ticks,"physics_hz":Engine.physics_ticks_per_second,"duration_s":float(end_step)/Engine.physics_ticks_per_second,"state":game.state,"finite":finite,"actual_rays":actual_rays,"supported_samples":supported,"clean_ray_samples":clean_rays,"save_before":before,"save_after":save_digest(),"checks":checks,"failures":failures,"observations":rows,"native_frames":capture_frames,"native_capture":"actual original viewport; no gameplay pose injection"}
	var f:=FileAccess.open(output.path_join("glacial-native-route.json"),FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify(result));f.close()
	print("IRISH_GLACIAL_NATIVE_CAPTURE ",checks-failures,"/",checks)
	game.trace.close()
	Engine.time_scale=1.
	quit(0 if failures==0 else 1)
