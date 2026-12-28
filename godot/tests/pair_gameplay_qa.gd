extends SceneTree
# Real mastery game. Qualification is fixture-only read-only, real launch
# and actual solver contact are ordinary game behavior, no staged body motion.
const Runtime=preload("res://scripts/career_runtime.gd")
var game:Node3D
var output:=""
var index:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var rc:=root.get_texture().get_image().save_png(output.path_join(name+".png"))
	if rc!=OK:quit(3)
	RenderingServer.render_loop_enabled=false
func snapshot()->Dictionary:
	var mat:ShaderMaterial=game.tire_visual.material_override
	var tex:Texture2D=mat.get_shader_parameter("pair_observed_rubber")
	var retained:Texture2D=mat.get_shader_parameter("class_photo_residual")
	var atlas:Texture2D=mat.get_shader_parameter("tread_atlas")
	return {"position":str(game.tire.global_position),"velocity":str(game.tire.linear_velocity),"spin":str(game.tire.angular_velocity),"mass":game.tire.mass,"inertia":str(game.tire.inertia),"camera":str(game.camera.global_transform),"score":game.stage_score,"state":game.state,"actual_mesh":str(game.tire_visual.mesh.get_aabb().size),"source_enabled":mat.get_shader_parameter("pair_observed_enabled"),"source":tex.resource_path if tex!=null else "","retained_photo":retained.resource_path if retained!=null else "","source_profile":str(mat.get_shader_parameter("source_art_profile")),"mesh_size":[game.tire_visual.mesh.get_aabb().size.x,game.tire_visual.mesh.get_aabb().size.y,game.tire_visual.mesh.get_aabb().size.z],"tread_row":int(mat.get_shader_parameter("pair_tread_row")),"tread_atlas":atlas.resource_path if atlas!=null else "","contact_a":str(mat.get_shader_parameter("contact_patch_a")),"contact_b":str(mat.get_shader_parameter("contact_patch_b"))}
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--tire-index="):index=arg.trim_prefix("--tire-index=").to_int()
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);await ticks(6)
	game.career.read_only=true
	var progress:Runtime.Progress=game.career.progress
	progress.clean_stars.assign([3,3,3,3,3,3]);progress.mastery_stars.assign([3,3,3,3,3,3])
	for i in 6:progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	progress.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2}
	progress.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	if not game._career_set_stage(1,Runtime.Progress.Mode.MASTERY):quit(4);return
	game._select_tire(index);await ticks(6)
	var id:String=Runtime.Progress.TIRE_IDS[index]
	if game.career.selected_id!=id:quit(5);return
	game.slow_enabled=false;game.aim_slider.value=0.;game.power_slider.value=game.power_slider.max_value
	var initial:=snapshot()
	var geometry:Array=game.tire_visual.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=geometry[Mesh.ARRAY_VERTEX]
	initial["vertex_hash"]=vertices.to_byte_array().hex_encode().sha256_text()
	initial["vertex_count"]=vertices.size()
	var physical_spec:=CareerTireArt.lookup(id)
	initial["nominal"]=[float(physical_spec.radius)*2.,float(physical_spec.radius)*2.,float(physical_spec.width)]
	initial["physical_spec"]=physical_spec
	await snap(id+"-ready")
	var start:Vector3=game.tire.global_position
	game.launch()
	var rows:Array=[]
	for i in 60:
		await physics_frame
		rows.append(snapshot())
		if i in [24,59]:await snap(id+"-rolling-%02d"%i)
	if game.tire.global_position.distance_to(start)<.05 or rows[0].state!="RUNNING":quit(6);return
	var f:=FileAccess.open(output.path_join("actual-game.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"id":id,"initial":initial,"rows":rows,"actual_distance":game.tire.global_position.distance_to(start),"actual_legal_launch":true}));f.close()
	quit()
