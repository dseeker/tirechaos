extends SceneTree
## Isolated presentation optical proxy diagnostic consuming exact previously recorded actual source.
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
# Presentation-only fixed120 director; do not write Engine.time_scale or source bodies.
func _film_time(t:float)->float:
	if t<.16:
		var u:=t/.16
		return t-.7*.16*(u*u*u-.5*u*u*u*u)
	var result:=t-.7*(t-.08)
	if t>2.95:
		var out_u:float=(t-2.95)/1.05
		result+=.7*1.05*(out_u*out_u*out_u-.5*out_u*out_u*out_u*out_u)
	return result
func _v4(v:Vector4)->Array[float]:return [v.x,v.y,v.z,v.w]
func _proxy_mesh(source:MeshInstance3D,parent:Node3D)->MeshInstance3D:
	var proxy:=MeshInstance3D.new()
	proxy.mesh=source.mesh # exact source mesh shared read-only
	if source.material_override!=null:proxy.material_override=source.material_override.duplicate() as Material
	parent.add_child(proxy);proxy.transform=source.transform
	return proxy
func _sample(records:Array,t:float)->Dictionary:
	var sample:=_film_time(t)*120.0
	var lo:=floori(sample);var hi:=ceili(sample);var f:=sample-float(lo)
	var a:Dictionary=records[lo];var b:Dictionary=records[hi]
	return {"lo":lo,"hi":hi,"fraction":f,"tire":_untransform(a.tire_pose).interpolate_with(_untransform(b.tire_pose),f),"piano":_untransform(a.piano_pose).interpolate_with(_untransform(b.piano_pose),f),"tire_local":_untransform(a.tire_visual_local).interpolate_with(_untransform(b.tire_visual_local),f),"chase":_untransform(a.camera_pose).interpolate_with(_untransform(b.camera_pose),f),"chase_fov":lerpf(float(a.camera_fov),float(b.camera_fov),f),"tire_v":_unvec(a.tire_v).lerp(_unvec(b.tire_v),f)}
func _arm(g:Node3D,body:CareerIntactPiano,record:Dictionary,fps:int)->Dictionary:
	var vp:=SubViewport.new()
	vp.name="IsolatedTimeLensProxy_"+str(fps)
	vp.size=Vector2i(1280,720)
	vp.own_world_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(vp)
	var scene:=Node3D.new();vp.add_child(scene)
	var tire_proxy:=Node3D.new();scene.add_child(tire_proxy)
	var piano_proxy:=Node3D.new();scene.add_child(piano_proxy)
	var tire_visual:=_proxy_mesh(g.tire_visual,tire_proxy)
	var mesh_identity:bool=tire_visual.mesh==g.tire_visual.mesh
	var visual_count:=0
	for node in body.get_children():
		if node is MeshInstance3D:
			var original:MeshInstance3D=node
			var proxy:=_proxy_mesh(original,piano_proxy)
			mesh_identity=mesh_identity and proxy.mesh==original.mesh and proxy.transform==original.transform and _mesh(proxy).surface_sha256==_mesh(original).surface_sha256
			if original.material_override!=null:mesh_identity=mesh_identity and proxy.material_override!=original.material_override and proxy.material_override.get_class()==original.material_override.get_class()
			visual_count+=1
	var cam:=Camera3D.new();scene.add_child(cam);cam.make_current()
	cam.near=g.camera.near;cam.far=g.camera.far
	var attrs:CameraAttributesPhysical=g.world.exposure.duplicate() as CameraAttributesPhysical
	cam.attributes=attrs
	var lens:=CinematicLens.new()
	var records:Array=record.window
	var start:Dictionary=records[0]
	var direct_contact:Dictionary=record.contacts[0]
	var first_sample:=_sample(records,0.0)
	tire_proxy.global_transform=first_sample.tire
	piano_proxy.global_transform=first_sample.piano
	cam.global_transform=_untransform(start.camera_pose);cam.fov=float(start.camera_fov)
	# Recorder preserved real FOV, not historical aperture/focus state.
	# Explicit diagnostic seed uses real source ready exposure and true depth.
	lens.bind(attrs)
	lens.focal_mm=12.0/tan(deg_to_rad(cam.fov*.5))
	lens.aperture=attrs.exposure_aperture
	lens.focus_m=maxf(.25,-cam.to_local(tire_proxy.global_position).z)
	lens._apply()
	var dir:=ImpactCinematic.new()
	var began:=dir.begin(cam,tire_proxy.global_position,_unvec(direct_contact.contact),_unvec(direct_contact.incoming),piano_proxy,.55,"B0-FUN-00")
	var spec:Dictionary=g.effective_spec()
	var radius:float=float(spec.radius)
	var width:float=float(spec.width)
	var rows:Array[Dictionary]=[]
	var last_internal:=-1
	var actual_steps:=0
	var paired_count:=0
	var both_count:=0
	var finite:=true
	var last_sample:Dictionary={}
	# Exact Godot 4.8 getter returns assigned world_3d, while the actual
	# active scenario and Node3D use find_world_3d() (own-world takes priority).
	var source_world:World3D=g.get_world_3d()
	var active_world:World3D=vp.find_world_3d()
	var assigned_world:World3D=vp.world_3d
	var valid_worlds:bool=is_instance_valid(source_world) and is_instance_valid(active_world)
	var distinct_resources:bool=valid_worlds and source_world.get_instance_id()!=active_world.get_instance_id() and source_world.get_space().is_valid() and active_world.get_space().is_valid() and source_world.get_space()!=active_world.get_space() and source_world.get_scenario().is_valid() and active_world.get_scenario().is_valid() and source_world.get_scenario()!=active_world.get_scenario()
	var isolated:bool=vp.own_world_3d and distinct_resources and cam.get_world_3d()==active_world and tire_proxy.get_world_3d()==active_world and piano_proxy.get_world_3d()==active_world
	var world_receipt:Dictionary={"own_world":vp.own_world_3d,"old_assigned_getter_gate":assigned_world!=source_world and cam.get_world_3d()==assigned_world and tire_proxy.get_world_3d()==assigned_world and piano_proxy.get_world_3d()==assigned_world,"assigned_world_id":str(assigned_world.get_instance_id()) if is_instance_valid(assigned_world) else "null","source_world_id":str(source_world.get_instance_id()) if valid_worlds else "null","active_world_id":str(active_world.get_instance_id()) if valid_worlds else "null","camera_world_id":str(cam.get_world_3d().get_instance_id()),"tire_world_id":str(tire_proxy.get_world_3d().get_instance_id()),"piano_world_id":str(piano_proxy.get_world_3d().get_instance_id()),"source_space_rid":str(source_world.get_space().get_id()) if valid_worlds else "null","active_space_rid":str(active_world.get_space().get_id()) if valid_worlds else "null","source_scenario_rid":str(source_world.get_scenario().get_id()) if valid_worlds else "null","active_scenario_rid":str(active_world.get_scenario().get_id()) if valid_worlds else "null","distinct_resources":distinct_resources}
	# Actual engine camera/optics run exactly one fixed internal tick
	# per presentation substep. Outer groups are nominal display schedules,
	# not measured frame pacing or physical display rendering.
	for display in range(fps*4+1):
		var target_internal:int=display*int(120/fps)
		for k in range(last_internal+1,target_internal+1):
			var t:=float(k)/120.0
			var dt:=0.0 if k==0 else 1.0/120.0
			dir.step_clock(dt)
			last_sample=_sample(records,t)
			tire_proxy.global_transform=last_sample.tire
			piano_proxy.global_transform=last_sample.piano
			tire_visual.transform=last_sample.tire_local
			var chase:Transform3D=last_sample.chase
			var chase_focus:=tire_proxy.global_position
			# Existing genuine director. Static height reads are allowed,
			# but no dynamic source physics world is queried or rewritten.
			# Polar collision handoff is intentionally NOT qualified.
			var planned:Dictionary=dir.pose(dt,cam,g.world,tire_proxy.global_position,radius,chase.origin,chase_focus,GroundEyeCamera.FOCAL_MM,false,width)
			cam.global_position=planned.position
			var optical_focus:Vector3=planned.focus
			var delta:=optical_focus-cam.global_position
			if delta.length()>.1:
				var axis:=Vector3.UP if absf(delta.normalized().dot(Vector3.UP))<.995 else Vector3.RIGHT
				cam.look_at(optical_focus,axis)
			var focus_subject:Vector3=tire_proxy.global_position.lerp(planned.target,.35 if dir.paired else 0.0)
			var depth:float=maxf(.25,-cam.to_local(focus_subject).z)
			var aperture:float=planned.aperture if planned.wide else lerpf(9.0,planned.aperture,clampf(g.camera.lens_effect_strength,0.0,1.0))
			lens.step(dt,attrs,planned.mm,aperture,depth,planned.wide,"IMPACT_MOVING_ORBIT")
			attrs.frustum_near=cam.near;attrs.frustum_far=cam.far
			cam.fov=lens.fov_degrees()
			actual_steps+=1
		last_internal=target_internal
		var tire_framed:=cam.is_position_in_frustum(tire_proxy.global_position)
		var piano_framed:=cam.is_position_in_frustum(piano_proxy.global_position)
		if dir.paired:
			paired_count+=1
			if tire_framed and piano_framed:both_count+=1
		var projection:=cam.get_camera_projection()
		finite=finite and cam.global_transform.is_finite() and tire_proxy.global_transform.is_finite() and piano_proxy.global_transform.is_finite() and is_finite(cam.fov)
		rows.append({"internal":last_internal,"nominal_s":float(last_internal)/120.0,"source_lo":last_sample.lo,"source_hi":last_sample.hi,"fraction":last_sample.fraction,"tire":_transform(tire_proxy.global_transform),"piano":_transform(piano_proxy.global_transform),"camera":_transform(cam.global_transform),"fov":cam.fov,"projection":[_v4(projection.x),_v4(projection.y),_v4(projection.z),_v4(projection.w)],"director":dir.snapshot(cam,tire_proxy.global_position),"optics":lens.snapshot(),"tire_framed":tire_framed,"piano_framed":piano_framed})
	var result:Dictionary={"fps_schedule":fps,"actual_internal_steps":actual_steps,"mesh_identity":mesh_identity,"source_visual_count":visual_count,"separate_world":isolated,"world_receipt":world_receipt,"began":began,"finite_actual":finite,"paired_count":paired_count,"both_framed_count":both_count,"rows":rows}
	vp.free()
	return result
func _run()->void:
	if OS.get_environment("CAREER_PIANO_TIME_LENS_PROXY_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("career-piano-time-lens-proxy-qa"):
		printerr("isolated disposable data directory required");quit(2);return
	var raw_path:=OS.get_environment("CAREER_PIANO_TIME_LENS_ACTUAL_RECORD")
	if not FileAccess.file_exists(raw_path) or FileAccess.get_sha256(raw_path)!="c2f77345a8ceb2d601ff541a2463847106ad6dfcca180f88a044163680345214":
		printerr("exact prior actual qualified contact record required");quit(2);return
	var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(raw_path))
	if not raw is Dictionary or raw.failures!=0 or not raw.one_x or raw.playback_qualified or raw.window.size()!=241:
		printerr("actual source record invalid");quit(2);return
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
	if not enabled or "--career-piano-time-lens-proxy" not in OS.get_cmdline_user_args():quit(2);return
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
	# Never launch live source. Exact source geometry matched via the same
	# Godot JSON round trip used by original source recorder.
	ck("actual source reconstructed exact recorded mesh/shape manifest",JSON.parse_string(JSON.stringify(geometry))==raw.geometry)
	ck("actual source same legal route metadata; remains frozen READY",g.state=="READY" and g.tire.freeze and body.freeze and absf(launch_speed-float(raw.speed_mps))<.000001 and Vector2(site.x,site.y).distance_to(Vector2(raw.site[0],raw.site[1]))<.00001 and absf(yaw-float(raw.aim))<.000001)
	if failures>0:quit(6);return
	var source_before:Dictionary={"frame":Engine.get_physics_frames(),"time_scale":Engine.time_scale,"tire":_transform(g.tire.global_transform),"tire_v":_v(g.tire.linear_velocity),"tire_w":_v(g.tire.angular_velocity),"piano":_transform(body.global_transform),"piano_v":_v(body.linear_velocity),"piano_w":_v(body.angular_velocity),"camera":_transform(g.camera.global_transform),"camera_fov":g.camera.fov,"lens":g.camera.lens.snapshot(),"score":g.stage_score,"ledger":g.career_hits.snapshot().duplicate(true),"state":g.state,"freeze":g.tire.freeze,"body_freeze":body.freeze}
	var results:Dictionary={}
	for fps in [30,60,120]:
		var result:Dictionary=_arm(g,body,raw,fps)
		results[str(fps)]=result
		ck("actual isolated source mesh proxies and director begins "+str(fps),result.mesh_identity and result.source_visual_count==30 and result.separate_world and result.began and result.finite_actual)
		ck("actual 481 internal camera/optical steps, expected presentation sample count "+str(fps),result.actual_internal_steps==481 and result.rows.size()==fps*4+1)
		var rows:Array=result.rows
		var first:Dictionary=rows.front();var last:Dictionary=rows.back()
		var min_mm:=INF;var max_mm:=0.0;var min_f:=INF;var max_f:=0.0
		for row in rows:
			min_mm=minf(min_mm,float(row.optics.focal_mm));max_mm=maxf(max_mm,float(row.optics.focal_mm))
			min_f=minf(min_f,float(row.optics.aperture_f));max_f=maxf(max_f,float(row.optics.aperture_f))
		ck("actual nonconstant focal length, aperture, camera pose and source proxies "+str(fps),max_mm-min_mm>1.0 and max_f-min_f>.10 and first.camera!=last.camera and first.tire!=last.tire and first.piano!=last.piano)
		ck("actual full four-second director and captured source tick mapping "+str(fps),absf(float(last.director.elapsed_real_s)-4.0)<.00001 and last.source_lo==194 and last.source_hi==195 and absf(float(last.fraction)-.82)<.00001)
		# Report actual frustum evidence; partial isolated director cannot
		# substitute original full career framing/handoff collision gate.
	var common:=true
	var full:Array=results["120"].rows
	for fps in [30,60]:
		var common_rows:Array=results[str(fps)].rows
		for k in common_rows.size():
			if common_rows[k]!=full[k*int(120/fps)]:common=false
	ck("actual isolated engine camera, optics, projection and mesh proxy common snapshots exact",common)
	var source_after:Dictionary={"frame":Engine.get_physics_frames(),"time_scale":Engine.time_scale,"tire":_transform(g.tire.global_transform),"tire_v":_v(g.tire.linear_velocity),"tire_w":_v(g.tire.angular_velocity),"piano":_transform(body.global_transform),"piano_v":_v(body.linear_velocity),"piano_w":_v(body.angular_velocity),"camera":_transform(g.camera.global_transform),"camera_fov":g.camera.fov,"lens":g.camera.lens.snapshot(),"score":g.stage_score,"ledger":g.career_hits.snapshot().duplicate(true),"state":g.state,"freeze":g.tire.freeze,"body_freeze":body.freeze}
	ck("actual source world and live body/camera/clock/score untouched during isolated presentation",source_before==source_after and source_after.time_scale==1.0 and _geometry(g,body)==geometry)
	var after_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	ck("actual unchanged saved progress and settings",before_save==after_save and FileAccess.get_sha256(settings_path)==settings_hash)
	var f:=FileAccess.open("user://career-piano-time-lens-proxy-witness.json",FileAccess.WRITE)
	if f==null:quit(7);return
	f.store_string(JSON.stringify({"source_record_sha256":FileAccess.get_sha256(raw_path),"diagnostic_only":true,"original_cinematic_gate_qualified":false,"live_gameplay_qualified":false,"full_handoff_qualified":false,"raster_qualified":false,"actual_source_before":source_before,"actual_source_after":source_after,"checks":checks,"failures":failures,"same_common_rows":common,"results":results,"save_before":before_save,"save_after":after_save,"settings_sha256":settings_hash,"geometry":geometry}))
	f.close();print("CAREER_PIANO_TIME_LENS_PROXY %d/%d"%[checks-failures,checks])
	quit(0 if failures==0 else 1)
