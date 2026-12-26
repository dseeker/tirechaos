extends SceneTree
## Actual natural career launch towards the authored arch, with normal game
## chase camera projection. No teleport, scoring, camera pose or fake hit.
func _initialize()->void:call_deferred("run")
func run()->void:
	var game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 4:await physics_frame
	for i in 6:game.career.progress.clean_stars[i]=2 if i<3 else 0
	if not game._career_set_stage(3,CareerProgress.Mode.CAREER):quit(1);return
	for i in 4:await physics_frame
	var body:VoxelSnowOutcrop=game.world.voxel_outcrop
	if not is_instance_valid(body):quit(1);return
	game._select_tire(5);game.slow_enabled=false
	var expected_native:bool="--require-native-voxel" in OS.get_cmdline_user_args()
	var expected_backend:String="voxel_tools_native" if expected_native or (VoxelOutcropMesher.native_available() and not "--voxel-fallback" in OS.get_cmdline_user_args()) else "baked_voxel_tools_fallback"
	var initial_hash:=VoxelOutcropMesher.geometry_hash(body.unit_mesh)
	var initial_shape:=body.collider.shape
	var angle:=fposmod(rad_to_deg(atan2(body.position.x-game.tire.position.x,-(body.position.z-game.tire.position.z))),360.0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bearing="):angle=arg.trim_prefix("--bearing=").to_float()
	# The exact authored west catchment deflects the central 270° shot.
	# Verified 271° is a deliberately adjusted legal launch bearing, not
	# a moved obstacle, repositioned tire, changed power or injected hit.
	game.aim_slider.value=angle;game.power_slider.value=game.power_slider.max_value
	print("NATURAL ARCH PLAN ",JSON.stringify({"body":str(body.position),"radius":body.radius_m,"name":str(body.name),"backend":body.backend,"launch":str(game.tire.position),"selected_tire":game.career.selected_id,"bearing":game.aim_slider.value,"power":game.power_slider.value,"power_max":game.power_slider.max_value}))
	game.launch()
	var closest:=INF
	var closest_point:=Vector3.ZERO
	var visible_frames:=0
	var close_frames:=0
	for i in 12000:
		await physics_frame
		var p:Vector3=game.tire.position
		var dist:=p.distance_to(body.position)
		if dist<closest:closest=dist;closest_point=p
		if i%3==0 and dist<90.0:
			close_frames+=1
			if game.camera.is_position_in_frustum(body.global_position):visible_frames+=1
		if game.state!="RUNNING" or game.total_path>900.0:break
	var hit_id:="rigid:"+str(body.name)
	var actual_hit:bool=game.career_hits.hits.has(hit_id)
	var contact:Dictionary=body.last_edit
	var geometry_changed:bool=body.edit_state>0 and initial_hash!=VoxelOutcropMesher.geometry_hash(body.unit_mesh) and initial_shape!=body.collider.shape
	var parity:bool=body.edit_state>0 and VoxelOutcropMesher.geometry_hash(body.unit_mesh)==VoxelOutcropMesher.geometry_hash(VoxelBasaltMesher.baked_unit(body.edit_state))
	var actual_excavation:bool=body.edit_state>0 and actual_hit and contact.get("removed_cells",0)>0 and contact.get("impulse_ns",0.)>=85. and contact.get("approach_mps",0.)>=5.
	var backend_ok:bool=body.backend==expected_backend and contact.get("backend","")==expected_backend
	var visibility_ok:bool=closest<20.0 and visible_frames>0 and close_frames>0
	var actual_chips:bool=body.chips.size()==7 and contact.get("debris_count",0)==7
	var ok:=visibility_ok and actual_excavation and geometry_changed and parity and backend_ok and actual_chips
	for witness in [[visibility_ok,"natural launch reached actual arch and camera frustum"],[actual_excavation,"real Jolt rigid hit and qualifying volcanic excavation"],[geometry_changed and parity,"deformed mesh and collider replaced, exact native/baked geometry parity"],[backend_ok,"expected native or explicitly baked backend"],[actual_chips,"seven physical spall fragments from natural impact"]]:
		print(("PASS " if witness[0] else "FAIL ")+str(witness[1]))
	print("NATURAL ARCH VISIBILITY ","PASS" if ok else "FAIL"," bearing=",angle," closest=",closest," position=",closest_point," framed=",visible_frames," near_samples=",close_frames," path=",game.total_path," actual_edit=",body.edit_state," hit_id=",hit_id," hit_logged=",actual_hit," fixed_hits=",game.fixed_hit_count," state=",game.state," score=",game.stage_score," contact=",JSON.stringify(body.last_edit))
	game.queue_free();await process_frame;quit(0 if ok else 1)
