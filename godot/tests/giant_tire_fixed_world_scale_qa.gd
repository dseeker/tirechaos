extends SceneTree
# Real mastery game. Qualification is fixture-only read-only, real launch
# and actual solver contact are ordinary game behavior, no staged body motion.
const Runtime=preload("res://scripts/career_runtime.gd")
var game:Node3D
var output:=""
var index:=11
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

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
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
	game._select_tire(0);await ticks(6)
	var origin:Vector3=game.tire.global_position
	var terrain_y:float=game.world.height(origin.x,origin.z)
	var cam_position:=Vector3(origin.x,0,origin.z-7.5)
	cam_position.y=game.world.height(cam_position.x,cam_position.z)+1.68
	var aim:=Vector3(origin.x,terrain_y+1.68,origin.z)
	var rows:Array=[]
	for i in [0,6,9,10,11,12,13,14]:
		game._select_tire(i);await ticks(6)
		var id:String=Runtime.Progress.TIRE_IDS[i]
		if game.career.selected_id!=id:quit(5);return
		# QA actual real world ready-only camera. No body movement or
		# force injection; same fixed human eye and actual ground height.
		game.set_process(false);game.set_physics_process(false)
		game.camera.global_position=cam_position;game.camera.look_at(aim)
		game.camera.fov=55.
		var camera_pose:=str(game.camera.global_transform)
		await snap("%02d-%s-fixed-world"%[i+1,id])
		var spec:Dictionary=game.effective_spec()
		rows.append({"id":id,"camera":camera_pose,"actual_camera_after_render":str(game.camera.global_transform),"camera_fov":game.camera.fov,"eye_height_m":cam_position.y-game.world.height(cam_position.x,cam_position.z),"distance_horizontal_m":7.5,"actual_tire":str(game.tire.global_position),"nominal_radius":spec.radius,"nominal_width":spec.width,"mass":game.tire.mass})
		game.set_process(true);game.set_physics_process(true)
	var f:=FileAccess.open(output.path_join("fixed-world-scale.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(rows));f.close()
	quit()
