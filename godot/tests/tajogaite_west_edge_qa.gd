extends SceneTree
# Actual user-accessible Free Explore mode and map confirmation; no debug
# tire pose or camera transform writes, no synthetic collision or score.
var failures:=0
var checks:=0
var capture_dir:=""
var captures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(g:Node3D,label:String)->void:
	if capture_dir.is_empty():return
	paused=true
	var pose:Transform3D=g.tire.global_transform
	RenderingServer.viewport_set_active(root.get_viewport_rid(),true)
	RenderingServer.render_loop_enabled=true
	for i in 12:await RenderingServer.frame_post_draw
	var rc:=root.get_texture().get_image().save_png(capture_dir.path_join(label+".png"))
	print("TAJ_WEST_NATIVE ",JSON.stringify({"label":label,"camera":LabTrace.vec(g.camera.global_position),"camera_rotation":LabTrace.vec(g.camera.global_rotation),"fov":g.camera.fov,"manual":g.camera.manual,"shot":g.camera.shot,"tire":LabTrace.vec(g.tire.global_position),"state":g.state,"render":RenderingServer.get_current_rendering_method(),"speed":g.tire.linear_velocity.length(),"path":g.total_path,"score":g.stage_score,"career_read_only":g.career.read_only}))
	check(rc==OK and g.tire.global_transform==pose,"actual native unaltered subject "+label)
	RenderingServer.render_loop_enabled=false
	RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	paused=false;captures+=1
func choose_camera(g:Node3D,wanted:int)->void:
	for i in DescentCamera.CYCLE_ORDER.size():
		if g.camera.manual==wanted:break
		g.camera.cycle()
	await ticks(120)
	check(g.camera.manual==wanted,"actual player camera choice "+DescentCamera.LABELS[wanted])
func wait_stage(target:int)->Node3D:
	for i in 500:
		await process_frame
		var g:=current_scene
		if is_instance_valid(g) and g.has_method("explore_stage_index") and int(g.call("explore_stage_index"))==target and is_instance_valid(g.get("world")) and g.get("state")=="READY" and is_instance_valid(g.get("exploration_panel")):return g
	return null
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):capture_dir=arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless":capture_dir=""
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		RenderingServer.render_loop_enabled=false;RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	var save_before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await ticks(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	check(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"actual free exploration mode card")
	set_meta(FreeExplorePlacement.STAGE_META,3)
	nav.hub.cards[11].pressed.emit()
	var g:=await wait_stage(3)
	if g==null:check(false,"actual Tajogaite Free Explore scene loaded");quit(2);return
	await ticks(3)
	var world:MountainWorld=g.world;var panel:FreeExplorePanel=g.exploration_panel
	check(world.regional_profile is TajogaiteSurveyRegion and g.career.exploring() and g.career.read_only and panel.visible,"actual native Tajogaite public Free Explore mode, no career records")
	var profile:=world.regional_profile as TajogaiteSurveyRegion
	var visual:=DisplayServer.get_name()!="headless";var halo_requested:=TajogaiteScenicHalo.requested()
	check((world.regional_stream.get_node_or_null("Tajogaite2022MeasuredScenicHalo")!=null)==(visual and halo_requested),"actual optional scenic state only")
	if visual and halo_requested:
		var mesh:=world.regional_stream.get_node_or_null("Tajogaite2022MeasuredScenicHalo") as MeshInstance3D
		if mesh==null:check(false,"actual measured halo exists");quit(4);return
		var arrays:Array=mesh.mesh.surface_get_arrays(0)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normal:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] is PackedColorArray else PackedColorArray()
		var packed_vertices:=PackedFloat32Array();var packed_normals:=PackedFloat32Array()
		for q in vertices:packed_vertices.append_array(PackedFloat32Array([q.x,q.y,q.z]))
		for q in normal:packed_normals.append_array(PackedFloat32Array([q.x,q.y,q.z]))
		var vh:=HashingContext.new();vh.start(HashingContext.HASH_SHA256);vh.update(packed_vertices.to_byte_array())
		var nh:=HashingContext.new();nh.start(HashingContext.HASH_SHA256);nh.update(packed_normals.to_byte_array())
		var ih:=HashingContext.new();ih.start(HashingContext.HASH_SHA256);ih.update(indices.to_byte_array())
		var low:=1.0;var high:=0.0;var faded:=0
		for c in colors:low=minf(low,c.a);high=maxf(high,c.a);faded+=int(c.a<.99999)
		var requested:=TajogaiteScenicHalo.edge_fade_requested()
		var material:=mesh.material_override as StandardMaterial3D
		if requested:
			check(colors.size()==vertices.size() and faded==222 and absf(low-45.0/255.0)<.00001 and absf(high-1.)<.001,"actual mesh retains nonzero measured boundary vertex alpha")
			check(material.vertex_color_use_as_albedo and material.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS,"actual optional coverage material consumes vertex opacity")
		else:
			check(colors.is_empty() and material.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"existing measured halo opaque when optional coverage fade disabled")
		print("TAJ_EDGE_RENDERED_MESH ",JSON.stringify({"vertex_count":vertices.size(),"index_count":indices.size(),"vertex_sha256":vh.finish().hex_encode(),"normal_sha256":nh.finish().hex_encode(),"index_sha256":ih.finish().hex_encode(),"color_count":colors.size(),"faded_vertices":faded,"min_alpha":low,"max_alpha":high,"edge_requested":requested,"transparency":material.transparency,"source_halo":profile.scenic_halo_review}))

	# Static topographic visibility analysis before testing: broad westward
	# view, gentle 24-degree flank (300,40,1011.59m actual 2024 height).
	# The second measured seat is a predeclared safety fallback only.
	var candidates:Array[Dictionary]=[{"point":Vector2(300,40),"bearing":90.,"source_altitude_m":1011.59},{"point":Vector2(380,-60),"bearing":105.,"source_altitude_m":946.98}]
	var selected:Dictionary={};var original:Vector3=g.tire.position
	for candidate in candidates:
		var q:Vector2=candidate.point
		if not panel.visible:panel.open()
		g.aim_slider.value=float(candidate.bearing)
		panel.tire_picker.select(CareerProgress.TIRE_IDS.find("luxury_car"))
		panel.map.selected=q;panel._picked(q)
		if panel.confirm_button.disabled:continue
		panel.confirm_button.pressed.emit()
		for i in 100:
			await physics_frame
			if not panel.busy:break
		if not panel.visible and g.career.selected_id=="luxury_car" and Vector2(g.tire.position.x,g.tire.position.z).distance_to(q)<.05:
			selected=candidate;break
		print("TAJ_WEST_REJECT ",q," ",panel.status.text)
	if selected.is_empty():check(false,"actual map confirms predeclared safe west-flank seat");quit(3);return
	await ticks(4)
	var at:Vector3=g.tire.global_position
	check(g.tire.freeze and g.tire.linear_velocity.length()<.001 and Vector2(at.x,at.z).distance_to(Vector2(selected.point))<.05 and at.distance_to(original)>150.,"actual public map places seated frozen tire on different source flank")
	var y:=world.height(at.x,at.z);var ray:=PhysicsRayQueryParameters3D.create(Vector3(at.x,y+30.,at.z),Vector3(at.x,y-30.,at.z),1);ray.exclude=[g.tire.get_rid()]
	var contact:=world.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not contact.is_empty() and contact.collider==world.surface and absf(contact.position.y-world.surface_fx_height(at.x,at.z))<.035,"actual source Jolt ground support at selected legal public seat")
	check(absf(y+700.-float(selected.source_altitude_m))<.05,"source altitude matches predeclared static measured coordinate")
	print("TAJ_WEST_PLACEMENT ",JSON.stringify({"selected":{"point":[selected.point.x,selected.point.y],"bearing":selected.bearing,"source_altitude_m":selected.source_altitude_m},"actual_position":LabTrace.vec(at),"ground_altitude_m":y+700.,"normal":LabTrace.vec(world.normal_at(at.x,at.z)),"actual_contact_error_m":absf(contact.position.y-world.surface_fx_height(at.x,at.z)),"manual":g.camera.manual,"halo":profile.scenic_halo_review}))
	await snap(g,"00-west-flank-ready")
	if not capture_dir.is_empty():
		await choose_camera(g,DescentCamera.Shot.DRONE)
		await snap(g,"01-west-flank-drone-ready")
		await choose_camera(g,DescentCamera.Shot.FORMATION)
	g.slow_enabled=false;g.aim_slider.value=float(selected.bearing)
	g.power_slider.value=lerpf(g.power_slider.min_value,g.power_slider.max_value,.85)
	g.launch();await ticks(1)
	check(g.state=="RUNNING" and not g.tire.freeze,"ordinary actual player release at 85 percent launch power toward west")
	var captured:Dictionary={}
	for i in 2400:
		await ticks(1)
		for threshold in [18.,42.,75.]:
			if g.state=="RUNNING" and g.total_path>=threshold and not captured.has(threshold):
				captured[threshold]=true
				await snap(g,"02-actual-roll-%02dm"%int(threshold))
		if captured.size()==3 or g.state!="RUNNING":break
	check(g.total_path>=42. and g.tire.global_position.distance_to(at)>20.,"genuine physical western rolling motion from public map seat")
	check(g.career.read_only and not bool(g.career.last_result.get("recorded",false)),"free explore never records career")
	var save_after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(save_before==save_after,"ordinary career save bytes unchanged")
	if not capture_dir.is_empty():check(captures>=4,"actual legal ready, drone and moving formation captures")
	print("TAJ_WEST_SUMMARY ",JSON.stringify({"checks":checks,"failures":failures,"captures":captures,"path":g.total_path,"speed":g.tire.linear_velocity.length(),"position":LabTrace.vec(g.tire.global_position),"score":g.stage_score,"state":g.state,"halo":profile.scenic_halo_review,"recorded":g.career.last_result.get("recorded",false),"save_preserved":save_before==save_after}))
	for child in g.find_children("*","AudioStreamPlayer3D",true,false):child.stop();child.stream=null
	for child in g.find_children("*","AudioStreamPlayer",true,false):child.stop();child.stream=null
	g.queue_free()
	for i in 12:await process_frame
	OS.delay_msec(300)
	for i in 6:await process_frame
	if not capture_dir.is_empty():RenderingServer.viewport_set_active(root.get_viewport_rid(),true)
	quit(1 if failures>0 else 0)
