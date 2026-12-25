extends SceneTree
# Native screenshots from real normal summit launches, not staged body states.
var path: String
var local_features:=false
var game: Node3D
func _initialize() -> void: call_deferred("run")
func frame() -> void:
	await physics_frame
	await process_frame
func snap(name: String) -> void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var result:=image.save_png(path.path_join(name+".png"))
	print("CAPTURE ",name," ",result," ",image.get_size())
	RenderingServer.render_loop_enabled=false
func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="): path=a.trim_prefix("--capture-dir=")
		if a=="--local-feature-views": local_features=true
	if path.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	game.practice_mode=true
	await frame()
	for b in [4,5]:
		game.load_stage(b,true)
		await frame()
		game._select_tire(1)
		game.power_slider.value=14
		game.aim_slider.value=0
		game.launch()
		if local_features:
			# Explicit staged test setups, not representations of complete summit runs.
			await frame()
			if b==4:
				game.tire.position=Vector3(135.0,game.world.lake_y+1.5,0)
				game.tire.linear_velocity=Vector3(14,-2,0)
				game.camera.manual=DescentCamera.Shot.CHASE
			else:
				var x:=10.0
				game.tire.position=Vector3(x,game.world.height(x,0)+1.2,0)
				game.tire.linear_velocity=Vector3(22,-1,0)
				game.camera.manual=DescentCamera.Shot.DRONE
			game.camera.initialized=false
			game.camera.shot_age=99
		var captured:=false
		for i in 11500:
			await frame()
			var p: Vector3=game.tire.position
			var speed: float=game.tire.linear_velocity.length()
			var clearance: float=p.y-game.world.height(p.x,p.z)-0.8
			if b==4 and p.x>122 and game.water_skips>0:
				# Manual chase camera is an available player view.
				game.camera.manual=DescentCamera.Shot.CHASE
				game.camera.shot_age=99
				for j in 16: await frame()
				await snap("4-02-local-lake-skip" if local_features else "4-02-lake-skip")
				captured=true
				break
			if b==5 and p.x>10 and speed>19 and clearance>2:
				game.camera.manual=DescentCamera.Shot.DRONE
				game.camera.shot_age=99
				for j in 10: await frame()
				await snap("5-02-local-airborne" if local_features else "5-02-airborne")
				captured=true
				break
			if game.state=="RESULTS": break
		print("ACTION ",b," ",captured," speed ",game.tire.linear_velocity.length()," water ",game.water_skips," position ",game.tire.position)
		game.camera.manual=0
		if not captured: quit(1);return
	quit(0)
