extends SceneTree
## Distinct actual legal Continue choice after genuine 70% result, no Replay selected.
## Original mandatory replay route RED stays; not a replay resolution or comparator waiver.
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
func _body_state(body:CareerIntactPiano)->Dictionary:
	if not is_instance_valid(body):return {}
	return {"id":body.get_instance_id(),"frame":Engine.get_physics_frames(),"pos":_v(body.global_position),"basis":[_v(body.global_basis.x),_v(body.global_basis.y),_v(body.global_basis.z)],"v":_v(body.linear_velocity),"w":_v(body.angular_velocity),"sleeping":body.sleeping,"server_sleeping":bool(PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_SLEEPING)),"parked":body.parked,"freeze":body.freeze,"parked_sleeping":body.parked_sleeping,"parked_v":_v(body.parked_v),"parked_w":_v(body.parked_w),"contacts":body.physical_contact_count}
func _run()->void:
	if OS.get_environment("CAREER_PIANO_SLEEP_CONTINUE_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("career-piano-sleep-continue-qa"):
		printerr("isolated disposable data directory required");quit(2);return
	var arm:=2
	var power_percent:=70
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--piano-route-arm="):arm=arg.trim_prefix("--piano-route-arm=").to_int()
		if arg.begins_with("--piano-lifecycle-power="):power_percent=arg.trim_prefix("--piano-lifecycle-power=").to_int()
	if arm!=2 or power_percent!=70:quit(2);return
	var before_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var settings_path:="user://tirechaos-settings.cfg"
	if not FileAccess.file_exists(settings_path):quit(2);return
	var settings_hash:=FileAccess.get_sha256(settings_path)
	var settings:=root.get_node_or_null("PlayerSettings")
	if not is_instance_valid(settings) or not bool(settings.get("values").get("reduce_motion",false)):printerr("actual existing Reduce Motion setting must be loaded true");quit(2);return
	var enabled:=CareerIntactPiano.enabled()
	var sleep_review:=CareerIntactPiano.sleep_review_enabled()
	var second:Dictionary={"attempted":false}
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
	g.power_slider.value=lerpf(g.power_slider.min_value,g.power_slider.max_value,float(power_percent)/100.0)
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
		samples.append({"step":i+1,"state":str(g.state),"tire_pos":_v(g.tire.global_position),"tire_v":_v(g.tire.linear_velocity),"piano_pos":_v(pos),"piano_v":_v(target.piano_body.linear_velocity) if enabled else [],"piano_parked":target.piano_body.parked if enabled else false,"ledger_hit":scored,"score":g.stage_score,"actual_body":_body_state(target.piano_body) if enabled else {}})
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
		var terminal_body_state:=_body_state(target.piano_body)
		ck("actual natural terminal parks sleeping intact body when review enabled",not sleep_review or (target.piano_body.parked and target.piano_body.freeze and target.piano_body.parked_sleeping))
		var terminal_ledger:Dictionary=g.career_hits.snapshot().duplicate(true)
		# Distinct user choice: both real result actions are available, choose
		# Continue directly, never press Replay. This does not qualify replay.
		var available_replay_frames:int=g.replay_samples.size()
		ck("actual result offers Replay and Continue; choose Continue without Replay",g.replay_button.visible and g.next_button.visible and available_replay_frames>1 and not g.replaying)
		ck("actual terminal pose and ledger remain intact before Continue",target.piano_body.transform.is_equal_approx(terminal_pose) and g.career_hits.snapshot()==terminal_ledger)
		# Distinct genuine repeat within the same world, via original recordless
		# Continue and F7 map controls. Existing exploration resets its own
		# trial ledger; never assert persistent cross-trial score or grant records.
		if not g.replaying:
			var body:=target.piano_body
			var target_identity:=target.get_instance_id()
			var world_identity:=world.get_instance_id()
			var prior_contacts:=body.physical_contact_count
			var old_tire_id:int=g.tire.get_instance_id()
			var second_body_start:=body.global_position
			var second_origin:=Vector2(second_body_start.x,second_body_start.z)
			second={"attempted":true,"replay_selected":false,"actual_replay_available_frames":available_replay_frames,"first_terminal":terminal_body_state,"before_continue":_body_state(body),"first_ledger":terminal_ledger,"prior_contacts":prior_contacts,"rows":[],"contacts":[]}
			g.next_button.pressed.emit()
			await _frames(3)
			ck("actual Continue returns same world and intact body, new read-only ledger",g.state=="READY" and g.world.get_instance_id()==world_identity and target.get_instance_id()==target_identity and body.transform.is_equal_approx(terminal_pose) and body.parked and g.career_hits.hits.is_empty() and g.stage_score==0 and g.career.exploring() and g.career.read_only)
			second.after_continue=_body_state(body)
			_key(KEY_F7);await process_frame
			var second_site:=second_origin-direction*offset
			if panel.visible:
				panel.tire_picker.select(CareerProgress.TIRE_IDS.find("monster_truck"))
				panel.map.selected=second_site;panel._picked(second_site)
				if not panel.confirm_button.disabled:
					panel.confirm_button.pressed.emit()
					for k in 100:
						await physics_frame
						if not panel.busy:break
			var second_ready:bool=not panel.visible and g.state=="READY" and g.career.selected_id=="monster_truck" and g.tire.freeze and g.tire.get_instance_id()!=old_tire_id and Vector2(g.tire.global_position.x,g.tire.global_position.z).distance_to(second_site)<.05 and body.transform.is_equal_approx(terminal_pose) and body.parked
			ck("actual second map placement beside real displaced body, no QA pose writes",second_ready)
			if second_ready:
				g.aim_slider.value=fposmod(rad_to_deg(yaw)+90.0,360.0) if g._radial_launch() else rad_to_deg(yaw)
				g.power_slider.value=lerpf(g.power_slider.min_value,g.power_slider.max_value,float(power_percent)/100.0)
				second.site=[second_site.x,second_site.y];second.actual_speed=g.speed;second.before_launch=_body_state(body)
				var actual_contacts:Array[Dictionary]=[]
				body.solver_contact.connect(func(d:Dictionary)->void:
					actual_contacts.append({"direct":bool(d.direct),"actor_id":d.actor.get_instance_id(),"frame":int(d.physics_frame),"impulse":float(d.estimated_impulse_ns),"signed_gap":float(d.signed_gap_m),"before":_v(d.body_before),"after":_v(d.body_after),"incoming":_v(d.incoming),"local_shape":int(d.local_shape),"other_shape":int(d.other_shape)}))
				var actor_id:int=g.tire.get_instance_id()
				var actual_release_safe:bool=FreeExplorePlacement.release_safe(g,world,second_site,g.base_tire_spec(),g.aim).is_empty()
				g.launch_button.pressed.emit()
				second.after_launch=_body_state(body)
				var actual_launch_ok:bool=g.state=="RUNNING" and not g.tire.freeze and not body.parked and actual_release_safe
				ck("actual second ordinary launch restored exact parked compound",actual_launch_ok and body.transform.is_equal_approx(terminal_pose))
				var precontact_sleep_rows:=0
				var first_wake_frame:=-1
				var max_second_movement:=0.
				for k in 600:
					await physics_frame
					actual_solver_one_x=actual_solver_one_x and Engine.time_scale==1.0
					actual_no_auto_cinematic=actual_no_auto_cinematic and not g.impact_cinematic.active and not g.wildlife_orbit.active and g.slow_time==0.0
					var row:=_body_state(body);row.step=k+1;row.tire=_v(g.tire.global_position);row.tire_v=_v(g.tire.linear_velocity);row.ledger=g.career_hits.hits.has(target.target_id);row.score=g.stage_score
					second.rows.append(row)
					if actual_contacts.is_empty() and bool(row.sleeping) and bool(row.server_sleeping):precontact_sleep_rows+=1
					if first_wake_frame<0 and not bool(row.sleeping):first_wake_frame=int(row.frame)
					max_second_movement=maxf(max_second_movement,body.global_position.distance_to(second_body_start))
					if g.state!="RUNNING":break
				second.contacts=actual_contacts;second.precontact_sleep_rows=precontact_sleep_rows;second.first_wake_frame=first_wake_frame;second.max_second_movement_m=max_second_movement
				var real_direct:=false
				for c in actual_contacts:
					if c.direct and int(c.actor_id)==actor_id and float(c.impulse)>=.045 and float(c.signed_gap)<=.0005 and int(c.local_shape)>=0 and int(c.other_shape)>=0:real_direct=true
				ck("actual retained solver sleep witnessed before second contact",not sleep_review or (precontact_sleep_rows>0 and first_wake_frame>0))
				ck("real second tire wakes and displaces same body through solver contact",real_direct and body.physical_contact_count>prior_contacts and max_second_movement>.05 and not target.broken and target.collision_layer==0)
				ck("actual second solver remains 1x and no automatic cinematic",actual_solver_one_x and actual_no_auto_cinematic)
				ck("actual recordless second trial unique ledger uses original target identity",g.career_hits.hits.has(target.target_id) and g.career.exploring() and g.career.read_only)
			else:ck("actual second direct lifecycle incomplete",false)
		else:ck("actual second direct lifecycle incomplete",false)
	elif enabled:ck("actual Continue lifecycle remains incomplete without genuine prior terminal",false)
	var after_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	ck("actual ordinary career save unchanged in read-only route",before_save==after_save)
	ck("actual existing settings file preserved and comfort remains true",FileAccess.get_sha256(settings_path)==settings_hash and bool(settings.get("values").get("reduce_motion",false)))
	var file:=FileAccess.open("user://career-piano-sleep-continue-witness.json",FileAccess.WRITE)
	if file==null:quit(7);return
	file.store_string(JSON.stringify({"diagnostic_only":true,"original_cinematic_gate_qualified":false,"original_replay_gate_qualified":false,"actual_result_choice":"continue_without_replay","actual_solver_one_x":actual_solver_one_x,"actual_no_auto_cinematic":actual_no_auto_cinematic,"settings_sha256":settings_hash,"enabled":enabled,"sleep_review":sleep_review,"power_percent_of_slider_span":power_percent,"second":second,"arm":arm,"target":"B0-FUN-00","site":[site.x,site.y],"aim":yaw,"speed_mps":launch_speed,"hit_frame":hit_frame,"max_piano_motion_m":max_piano_motion,"samples":samples,"checks":checks,"failures":failures,"save_before":before_save,"save_after":after_save}))
	file.close();print("CAREER_PIANO_SLEEP_CONTINUE %d/%d"%[checks-failures,checks])
	quit(0 if failures==0 else 1)
