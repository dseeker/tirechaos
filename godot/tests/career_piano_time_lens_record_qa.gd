extends SceneTree
## Separate actual 1x contact recorder. No live presentation or lifecycle qualification.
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
func _transform(t:Transform3D)->Array:return [_v(t.origin),_v(t.basis.x),_v(t.basis.y),_v(t.basis.z)]
func _sha(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func _mesh(m:MeshInstance3D)->Dictionary:
	if not is_instance_valid(m) or m.mesh==null:return {}
	var surfaces:Array[String]=[]
	for i in m.mesh.get_surface_count():surfaces.append(_sha(var_to_bytes(m.mesh.surface_get_arrays(i))))
	var material:=m.material_override
	return {"class":m.mesh.get_class(),"path":m.mesh.resource_path,"surface_sha256":surfaces,"aabb_pos":_v(m.mesh.get_aabb().position),"aabb_size":_v(m.mesh.get_aabb().size),"local":_transform(m.transform),"material_class":material.get_class() if material!=null else "","material_path":material.resource_path if material!=null else "","shader_sha256":_sha((material as ShaderMaterial).shader.code.to_utf8_buffer()) if material is ShaderMaterial and (material as ShaderMaterial).shader!=null else ""}
func _geometry(g:Node3D,b:CareerIntactPiano)->Dictionary:
	var meshes:Array[Dictionary]=[];var shapes:Array[Dictionary]=[]
	for node in b.get_children():
		if node is MeshInstance3D:meshes.append(_mesh(node))
		if node is CollisionShape3D:
			var box:=node.shape as BoxShape3D
			if box!=null:shapes.append({"local":_transform(node.transform),"size":_v(box.size)})
	return {"tire_mesh":_mesh(g.tire_visual),"piano_meshes":meshes,"piano_shapes":shapes}
func _contact(d:Dictionary)->Dictionary:
	return {"solver_frame":int(d.physics_frame),"receipt_frame":Engine.get_physics_frames(),"direct":bool(d.direct),"actor":str(d.actor.name),"estimated_impulse_ns":float(d.estimated_impulse_ns),"signed_gap_m":float(d.signed_gap_m),"local_shape":int(d.local_shape),"other_shape":int(d.other_shape),"contact":_v(d.contact),"other_contact":_v(d.other_contact),"normal":_v(d.normal),"estimated_impulse":_v(d.estimated_impulse),"incoming":_v(d.incoming),"actor_after":_v(d.actor_after),"body_before":_v(d.body_before),"body_after":_v(d.body_after),"body_spin_after":_v(d.body_spin_after),"body_pose":_transform(d.pose)}
func _unvec(v:Array)->Vector3:return Vector3(v[0],v[1],v[2])
func _untransform(t:Array)->Transform3D:return Transform3D(Basis(_unvec(t[1]),_unvec(t[2]),_unvec(t[3])),_unvec(t[0]))
func _run()->void:
	if OS.get_environment("CAREER_PIANO_TIME_LENS_RECORD_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("career-piano-time-lens-record-qa"):
		printerr("isolated disposable data directory required");quit(2);return
	var arm:=0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--piano-route-arm="):arm=arg.trim_prefix("--piano-route-arm=").to_int()
	if arm!=2:quit(2);return
	var before_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var settings_path:="user://tirechaos-settings.cfg"
	if not FileAccess.file_exists(settings_path):quit(2);return
	var settings_hash:=FileAccess.get_sha256(settings_path)
	var settings:=root.get_node_or_null("PlayerSettings")
	if not is_instance_valid(settings) or not bool(settings.get("values").get("reduce_motion",false)):printerr("actual existing Reduce Motion setting must be loaded true");quit(2);return
	var enabled:=CareerIntactPiano.enabled()
	if not enabled or "--career-piano-time-lens-record" not in OS.get_cmdline_user_args():quit(2);return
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
	var body:=target.piano_body
	var original_body_pos:=body.global_position
	var geometry:=_geometry(g,body)
	ck("actual source mesh/shape manifest exact 30+30 and tire mesh",geometry.piano_meshes.size()==30 and geometry.piano_shapes.size()==30 and not geometry.tire_mesh.is_empty() and not geometry.tire_mesh.surface_sha256.is_empty())
	if failures>0:quit(6);return
	var direct_contacts:Array[Dictionary]=[]
	body.solver_contact.connect(func(data:Dictionary):
		if data.actor==g.tire and bool(data.direct):
			direct_contacts.append(_contact(data))
	)
	var tire_start:Vector3=g.tire.global_position
	g.launch_button.pressed.emit()
	ck("actual ordinary launch begins running",g.state=="RUNNING" and not g.tire.freeze)
	# Read only: engine physics_frame emits before scene _physics_process;
	# preserve exact absolute engine frame and each source pose as observed.
	# Do not pause, reset or alter the run during the separate contact window.
	var rows:Array[Dictionary]=[]
	var one_x:=true
	var contiguous:=true
	var last_frame:=-1
	var first_solver:=-1
	for i in 12000:
		await physics_frame
		if not is_instance_valid(g) or not is_instance_valid(body):break
		var frame:=Engine.get_physics_frames()
		if last_frame>=0 and frame!=last_frame+1:contiguous=false
		last_frame=frame
		one_x=one_x and Engine.time_scale==1.0 and not g.impact_cinematic.active and not g.wildlife_orbit.active and not g.paused
		rows.append({"frame":frame,"stage_tick":g.tick,"state":str(g.state),"time_scale":Engine.time_scale,"tire_pose":_transform(g.tire.global_transform),"tire_v":_v(g.tire.linear_velocity),"tire_w":_v(g.tire.angular_velocity),"piano_pose":_transform(body.global_transform),"piano_v":_v(body.linear_velocity),"piano_w":_v(body.angular_velocity),"piano_parked":body.parked,"tire_visual_local":_transform(g.tire_visual.transform),"camera_pose":_transform(g.camera.global_transform),"camera_fov":g.camera.fov,"score":g.stage_score,"ledger_hit":g.career_hits.hits.has(target.target_id)})
		if first_solver<0 and not direct_contacts.is_empty():first_solver=int(direct_contacts[0].solver_frame)
		if first_solver>=0 and frame>=first_solver+241:break
		if g.state!="RUNNING":break
	ck("actual contiguous one-x engine callback window, no active camera speed change",contiguous and one_x and Engine.physics_ticks_per_second==120)
	ck("genuine authored direct target solver contact and one ledger hit",first_solver>=0 and not direct_contacts.is_empty() and g.career_hits.hits.has(target.target_id) and body.physical_contact_count>0)
	var matches:Array[Dictionary]=[]
	var anchor:Dictionary={}
	var window:Array[Dictionary]=[]
	if first_solver>=0 and not direct_contacts.is_empty():
		var c:=direct_contacts[0];var actual_pose:=_untransform(c.body_pose)
		for row in rows:
			# Source direct-state pose and scene publication can differ by one
			# publication callback. Require same exact actual velocity and a
			# uniquely associated physical pose; publish residual, not hide it.
			var publication_frame:int=int(row.frame)
			if publication_frame not in [first_solver,first_solver+1]:continue
			var published_pose:Transform3D=_untransform(row.piano_pose)
			var dr:float=published_pose.origin.distance_to(actual_pose.origin)
			var db:float=maxf(maxf(published_pose.basis.x.distance_to(actual_pose.basis.x),published_pose.basis.y.distance_to(actual_pose.basis.y)),published_pose.basis.z.distance_to(actual_pose.basis.z))
			if row.piano_v==c.body_after and dr<=.0001 and db<=.0001:matches.append({"frame":publication_frame,"position_error_m":dr,"basis_error":db})
		if matches.size()==1:
			anchor=matches[0]
			for row in rows:
				if int(row.frame)>=int(anchor.frame) and int(row.frame)<=int(anchor.frame)+240:window.append(row)
	ck("unique actual source contact pose / exact velocity at solver publication boundary",matches.size()==1)
	ck("241 contiguous real active post-contact snapshots (no synthetic or interpolated input)",window.size()==241 and window.front().state=="RUNNING" and window.back().state=="RUNNING" and window.back().frame-window.front().frame==240)
	ck("actual source target remains intact and real displacement",not target.broken and body.visible and body.global_position.distance_to(original_body_pos)>.05)
	var after_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	ck("actual read-only progress/settings unchanged",before_save==after_save and FileAccess.get_sha256(settings_path)==settings_hash)
	var f:=FileAccess.open("user://career-piano-time-lens-record-witness.json",FileAccess.WRITE)
	if f==null:quit(7);return
	f.store_string(JSON.stringify({"diagnostic_only":true,"playback_qualified":false,"lifecycle_qualified":false,"original_cinematic_gate_qualified":false,"arm":arm,"site":[site.x,site.y],"aim":yaw,"speed_mps":launch_speed,"target":target.target_id,"body_mass_kg":body.mass,"tire_mass_kg":g.tire.mass,"geometry":geometry,"physics_hz":Engine.physics_ticks_per_second,"one_x":one_x,"contiguous":contiguous,"rows":rows,"contacts":direct_contacts,"anchor_matches":matches,"anchor":anchor,"window":window,"checks":checks,"failures":failures,"settings_sha256":settings_hash,"save_before":before_save,"save_after":after_save}))
	f.close();print("CAREER_PIANO_TIME_LENS_RECORD %d/%d"%[checks-failures,checks])
	quit(0 if failures==0 else 1)
