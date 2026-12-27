extends SceneTree
## Actual real native game READY/rolling screenshots for the two road source
## classes only. Earned fixture exposes classes; launch itself is real and
## unmodified, with same legal aim/power and physics timestep in both arms.
const Runtime=preload("res://scripts/career_runtime.gd")
var game:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var rc:=image.save_png(output.path_join(name+".png"))
	print("ROAD PHOTO VIEW ",name," size=",image.get_size()," err=",rc)
	RenderingServer.render_loop_enabled=false
	if rc!=OK:quit(3)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	for index in [4,5]:
		game=load("res://scenes/descent_next_gen.tscn").instantiate()
		root.add_child(game)
		await ticks(6)
		var progress:Runtime.Progress=game.career.progress
		progress.clean_stars=[3,3,3,3,3,3]
		progress.mastery_stars=[3,3,3,3,3,3]
		game._career_set_stage(0,Runtime.Progress.Mode.MASTERY)
		game._select_tire(index)
		var id:String=Runtime.Progress.TIRE_IDS[index]
		if game.career.selected_id!=id:quit(4);return
		game.aim_slider.value=18.
		game.power_slider.value=game.power_slider.max_value
		await ticks(5)
		await snap(id+"-ready")
		var start:Vector3=game.tire.global_position
		game.launch()
		await ticks(90)
		if game.tire.global_position.distance_to(start)<.05 or game.tire.linear_velocity.length()<.05:quit(5);return
		print("ROAD PHOTO PHYSICS ",JSON.stringify({"id":id,"mass":game.tire.mass,"position":str(game.tire.global_position),"start":str(start),"speed":game.tire.linear_velocity.length(),"distance":game.tire.global_position.distance_to(start)}))
		await snap(id+"-rolling")
		root.remove_child(game);game.queue_free();await process_frame
	quit()
