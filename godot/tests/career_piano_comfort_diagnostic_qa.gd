extends SceneTree
## Separate actual existing comfort preference diagnostic only. Original cinematic RED remains.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("_run")
func ck(label:String,ok:bool)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _frames(n:int)->void:
	for i in n:await physics_frame
func _key(code:Key)->void:
	var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=true;Input.parse_input_event(e)
	e=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=false;Input.parse_input_event(e)
func _v(v:Vector3)->Array[float]:return [v.x,v.y,v.z]
func _run()->void:
	if OS.get_environment("CAREER_PIANO_COMFORT_DIAGNOSTIC_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("career-piano-comfort-qa"):
		printerr("isolated disposable data directory required");quit(2);return
	var arm:=0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--piano-route-arm="):arm=arg.trim_prefix("--piano-route-arm=").to_int()
	if arm<0 or arm>=18:quit(2);return
	var before_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var settings_path:="user://tirechaos-settings.cfg"
	if not FileAccess.file_exists(settings_path):quit(2);return
	var settings_hash:=FileAccess.get_sha256(settings_path)
	var settings:=root.get_node_or_null("PlayerSettings")
	if not is_instance_valid(settings) or not bool(settings.get("values").get("reduce_motion",false)):printerr("actual existing Reduce Motion setting must be loaded true");quit(2);return
	var enabled:=CareerIntactPiano.enabled()
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await _frames(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	set_meta(FreeExplorePlacement.STAGE_META,0);nav.hub.cards[11].pressed.emit()
	var g:Node3D
	for i in 500:
		await process_frame
		var candidate:=current_scene
		if is_instance_valid(candidate) and candidate.has_method("explore_stage_index") and int(candidate.call("explore_stage_index"))==0 and is_instance_valid(candidate.get("world")) and candidate.get("state")=="READY" and is_instance_valid(candidate.get("exploration_panel")):
			g=candidate;break
	if g==null:ck("actual Irish exploration READY",false);quit(3);return
	await _frames(3)
	var world:MountainWorld=g.world;var panel:FreeExplorePanel=g.exploration_panel
	ck("actual read-only exploration world and original map panel",g.career.exploring() and g.career.read_only and panel.visible)
	ck("actual existing loaded comfort preference honored by live camera",bool(g.camera.reduce_motion) and bool(settings.get("values").get("reduce_motion",false)))
	var target:DescentTarget
	for t in world.targets.get_children():
		if t is DescentTarget and t.prop_catalog_id==CareerIntactPiano.RECIPE and t.target_id=="B0-FUN-00":target=t;break
	if target==null:ck("actual original authored Irish piano exists",false);quit(4);return
	var source_pose:=target.global_transform
	ck("only actual enabled pilot chooses finite child",is_instance_valid(target.piano_body)==enabled)
	if enabled:
		var b:=target.piano_body
		ck("source proxy disabled and exact body starts frozen",target.collision_layer==0 and target.collision_mask==0 and b.freeze and b.parked and absf(b.mass-88.0)<.0001)
		ck("actual physical server30 shapes, original30 visuals",PhysicsServer3D.body_get_shape_count(b.get_rid())==30 and b.get_child_count()==60 and target.prop_pieces.size()==30)
		var exact:=true
		var index:=0
		for c in b.get_children():
			if c is CollisionShape3D:
				var p:Dictionary=target.prop_pieces[index]
				exact=exact and c.shape==p.shape and c.global_transform.is_equal_approx(source_pose*p.transform)
				index+=1
		ck("actual original collision world pose geometry exact",exact and index==30)
		if world.regional_profile:ck("actual streaming register contains piano",target in world.regional_cartons)
	else:
		ck("ordinary proxy unchanged, actual30 original shapes",target.collision_layer==2 and target.collision_mask==(4|8) and PhysicsServer3D.body_get_shape_count(target.get_rid())==30 and target.prop_pieces.size()==30)
	# Predeclared map-placement fan from the actual source geometry only.
	# Neither target nor tire is teleported by QA; actual map selection and
	# confirmation invokes the production safety/physical ground checks.
	var p:=Vector2(source_pose.origin.x,source_pose.origin.z)
	var z:=Vector2(source_pose.basis.z.x,source_pose.basis.z.z).normalized()
	var x:=Vector2(source_pose.basis.x.x,source_pose.basis.x.z).normalized()
	var n:=world.normal_at(p.x,p.y);var down:=Vector2(n.x,n.z).normalized()
	if down.length_squared()<.2:down=Vector2.RIGHT
	var directions:Array[Vector2]=[z,-z,down,-down,x,-x]
	var direction:=directions[arm%6]
	var distances:Array[float]=[4.5,6.0,8.0]
	var offset:=distances[floori(float(arm)/6.0)]
	var site:=p-direction*offset
	print("PIANO LEGAL ROUTE ARM ",arm," site ",site," direction ",direction," authored ",source_pose.origin)
	panel.tire_picker.select(CareerProgress.TIRE_IDS.find("monster_truck"))
	panel.map.selected=site;panel._picked(site)
	if panel.confirm_button.disabled:ck("predeclared legal marker confirmed",false);quit(5);return
	panel.confirm_button.pressed.emit()
	for i in 100:
		await physics_frame
		if not panel.busy:break
	ck("actual map-confirmed selected monster tire frozen at requested spot",not panel.visible and g.career.selected_id=="monster_truck" and g.tire.freeze and Vector2(g.tire.global_position.x,g.tire.global_position.z).distance_to(site)<.05)
	if panel.visible or g.career.selected_id!="monster_truck":quit(5);return
	var yaw:=atan2(direction.y,direction.x)
	g.aim_slider.value=fposmod(rad_to_deg(yaw)+90.0,360.0) if g._radial_launch() else rad_to_deg(yaw)
	g.power_slider.value=g.power_slider.max_value
	var launch_speed:float=g.speed
	ck("legal actual release controls and unchanged authored seat",launch_speed<=float(g.power_slider.max_value) and launch_speed>0.0 and target.global_transform.is_equal_approx(source_pose) and FreeExplorePlacement.release_safe(g,world,site,g.base_tire_spec(),g.aim).is_empty())
	var tire_start:Vector3=g.tire.global_position
	g.launch_button.pressed.emit()
	ck("actual ordinary launch begins running",g.state=="RUNNING" and not g.tire.freeze)
	var samples:Array[Dictionary]=[]
	var actual_solver_one_x:=true
	var actual_no_auto_cinematic:=true
	var hit_frame:=-1
	var pause_checked:=false
	var resume_checked:=false
	var original_body_pos:=target.piano_body.global_position if enabled else target.global_position
	var max_piano_motion:=0.0
	for i in 12000:
		await physics_frame
		if not is_instance_valid(g) or not is_instance_valid(target):break
		actual_solver_one_x=actual_solver_one_x and Engine.time_scale==1.0
		actual_no_auto_cinematic=actual_no_auto_cinematic and not g.impact_cinematic.active and not g.wildlife_orbit.active and g.slow_time==0.0
		var pos:=target.piano_body.global_position if enabled else target.global_position
		var scored:bool=g.career_hits.hits.has(target.target_id)
		if enabled:max_piano_motion=maxf(max_piano_motion,pos.distance_to(original_body_pos))
		if scored and hit_frame<0:hit_frame=i+1
		samples.append({"step":i+1,"state":str(g.state),"tire_pos":_v(g.tire.global_position),"tire_v":_v(g.tire.linear_velocity),"piano_pos":_v(pos),"piano_v":_v(target.piano_body.linear_velocity) if enabled else [],"piano_parked":target.piano_body.parked if enabled else false,"ledger_hit":scored,"score":g.stage_score})
		if enabled and scored and hit_frame>=0 and i>hit_frame+6 and not pause_checked and g.state=="RUNNING":
			var body:=target.piano_body
			_key(KEY_P)
			for wait in 12:
				await physics_frame
				if g.paused:break
			var saved_pose:=body.global_transform;var saved_v:=body.parked_v;var saved_w:=body.parked_w
			await _frames(3)
			pause_checked=g.paused and body.parked and body.freeze and body.global_transform.is_equal_approx(saved_pose) and body.parked_v.is_equal_approx(saved_v) and body.parked_w.is_equal_approx(saved_w)
			_key(KEY_P);await _frames(3)
			resume_checked=not g.paused and (not body.parked or (world.regional_profile and not world.regional_stream.fine.has(world.regional_stream._key(body.global_position))))
		if g.state=="RESULTS":break
	ck("genuine target actually appears in same stage unique hit ledger",hit_frame>=0 and g.career_hits.hits.has(target.target_id))
	ck("actual natural physical path moved from legal release",g.tire.global_position.distance_to(tire_start)>.15)
	ck("actual solver time scale one and no automatic cinematic throughout run",actual_solver_one_x and actual_no_auto_cinematic)
	if enabled:
		ck("actual direct finite body received genuine solver contact",target.piano_body.physical_contact_count>0)
		ck("intact ledger category never claims fracture",str(g.career_hits.hits.get(target.target_id,{}).get("category","")) in ["DISPLACED TARGET","RESISTED TARGET","CHAIN TARGET"])
		ck("actual intact body displaced without retiring source proxy",max_piano_motion>.05 and not target.broken and target.visible and target.piano_body.visible and target.collision_layer==0)
		ck("actual pause/resume preserves finite state",pause_checked and resume_checked)
	ck("natural terminal reached under bound, no forced finish",g.state=="RESULTS")
	if enabled and g.state=="RESULTS" and g.replay_samples.size()>1:
		var terminal_pose:=target.piano_body.transform
		var terminal_ledger:Dictionary=g.career_hits.snapshot().duplicate(true)
		g.replay_button.pressed.emit()
		ck("actual replay opens frozen finite body",g.replaying and target.piano_body.freeze)
		var visited_other_pose:=false
		for i in 2400:
			await physics_frame
			if not target.piano_body.transform.is_equal_approx(terminal_pose):visited_other_pose=true
			if not g.replaying:break
		ck("actual replay restores terminal pose and ledger",not g.replaying and visited_other_pose and target.piano_body.transform.is_equal_approx(terminal_pose) and g.career_hits.snapshot()==terminal_ledger)
		# Actual stage reload path. No direct target transform write.
		var old_target_id:=target.get_instance_id()
		_key(KEY_R)
		for i in 500:
			await process_frame
			if is_instance_valid(g.world) and g.state=="READY":break
		var fresh:DescentTarget
		for t in g.world.targets.get_children():
			if t is DescentTarget and t.target_id=="B0-FUN-00":fresh=t;break
		ck("actual new stage fresh original finite seat and target identity",is_instance_valid(fresh) and fresh.get_instance_id()!=old_target_id and is_instance_valid(fresh.piano_body) and fresh.piano_body.freeze and fresh.global_transform.is_equal_approx(source_pose))
	elif enabled:ck("actual replay and reset lifecycle remains incomplete",false)
	var after_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	ck("actual ordinary career save unchanged in read-only route",before_save==after_save)
	ck("actual existing settings file preserved and comfort remains true",FileAccess.get_sha256(settings_path)==settings_hash and bool(settings.get("values").get("reduce_motion",false)))
	var file:=FileAccess.open("user://career-piano-comfort-diagnostic-witness.json",FileAccess.WRITE)
	if file==null:quit(7);return
	file.store_string(JSON.stringify({"diagnostic_only":true,"original_cinematic_gate_qualified":false,"actual_solver_one_x":actual_solver_one_x,"actual_no_auto_cinematic":actual_no_auto_cinematic,"settings_sha256":settings_hash,"enabled":enabled,"arm":arm,"target":"B0-FUN-00","site":[site.x,site.y],"aim":yaw,"speed_mps":launch_speed,"hit_frame":hit_frame,"max_piano_motion_m":max_piano_motion,"samples":samples,"checks":checks,"failures":failures,"save_before":before_save,"save_after":after_save}))
	file.close();print("CAREER_PIANO_COMFORT_DIAGNOSTIC %d/%d"%[checks-failures,checks])
	quit(0 if failures==0 else 1)
