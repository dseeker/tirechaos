extends SceneTree
# Native screenshots from actual summit releases, plus an explicitly labeled
# overview inspection camera and optional staged local skip.
var game: Node3D
var capture_path: String
var local_only:=false
var everest_only:=false
var overview_only:=false
func _initialize() -> void: call_deferred("run")
func frame() -> void:
	await physics_frame
	await process_frame
func snap(label: String,draws:=2) -> void:
	RenderingServer.render_loop_enabled=true
	for i in draws:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(capture_path.path_join(label+".png"))," ",im.get_size())
	RenderingServer.render_loop_enabled=false
func launch(b:int,power:float,index:int) -> void:
	if game.biome!=b or game.state!="READY":
		game.load_stage(b,true)
		await frame()
	game._select_tire(index)
	game.power_slider.value=power
	game.aim_slider.value=0.0
	game.launch()
	await frame()
func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="): capture_path=a.trim_prefix("--capture-dir=")
		if a=="--local-only": local_only=true
		if a=="--everest-only": everest_only=true
		if a=="--overview-only": overview_only=true
	if capture_path.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(capture_path)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	game.practice_mode=true
	await frame()
	if not local_only and not everest_only:
		if game.biome!=4:
			game.load_stage(4,true)
			await frame()
		game.set_process(false)
		# Inspection camera only; the rendered terrain, four tarns and all
		# lighting are from the live game, not a pasted image.
		game.camera.position=Vector3(85.0,139.0,-55.0)
		game.camera.look_at(Vector3(85.0,35.0,0.0))
		game.camera.fov=48.0
		await snap("01-swiss-tarns-inspection")
		if overview_only: quit(0);return
		game.set_process(true)
		await launch(4,12.0,0)
		var visited: Dictionary={}
		var saw_skip:=false
		for i in 11500:
			await frame()
			if game.active_water_site>=0 and not visited.has(game.active_water_site):
				var site:int=game.active_water_site
				visited[site]=true
				for j in 17: await frame()
				await snap("02-swiss-natural-pond-%d"%site,3)
				print("NATURAL POND ",site," entries ",game.water_entries," skips ",game.water_skips," position ",game.tire.position)
				saw_skip=saw_skip or game.water_skips>0
			if game.state=="RESULTS" or visited.size()>=3: break
		print("NATURAL SWISS SITES ",visited.keys()," skips ",game.water_skips)
	elif local_only:
		await launch(4,8.0,0)
		game.tire.position=Vector3(137.0,game.world.water_surface_at(137,0)+0.75,0)
		game.tire.linear_velocity=Vector3(14,-2,0)
		game.tire.angular_velocity=Vector3(0,0,-28)
		game.camera.initialized=false
		game.camera.manual=0
		for i in 600:
			await frame()
			if game.water_skips>0:
				for j in 24: await frame()
				await snap("03-swiss-local-physics-skip",4)
				print("STAGED SKIP ",game.water_skips," position ",game.tire.position)
				break
		quit(0)
		return
	if not everest_only:
		quit(0)
		return
	await launch(5,14.0,1)
	for i in 11500:
		await frame()
		var p:Vector3=game.tire.position
		var clearance:float=p.y-game.world.height(p.x,p.z)
		if game.camera.shot==DescentCamera.Shot.DRONE and clearance>6.0 and game.tire.linear_velocity.length()>18:
			await snap("04-everest-natural-cliff-reveal",3)
			print("NATURAL EVEREST ",game.tire.linear_velocity.length()," clearance ",clearance," position ",p)
			break
		if game.state=="RESULTS": break
	quit(0)
