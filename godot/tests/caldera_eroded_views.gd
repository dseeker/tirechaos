extends SceneTree
## Actual game scene, fixed matched diagnostic camera (not gameplay footage).
const EYE:=Vector3(1465.820,254.852,-295.769)
const AIM:=Vector3(1451.617,227.457,-274.644)
var game:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func snap(name:String,eye:Vector3,target:Vector3,fov:float)->void:
	var p:=Vector2(eye.x,eye.z)
	var profile:CalderaRadialRegion=game.world.regional_profile
	game.world.sync_region(Vector3(p.x,profile.height(p.x,p.y),p.y),Vector3.ZERO)
	game.camera.global_position=eye;game.camera.look_at(target);game.camera.fov=fov
	if is_instance_valid(game.world.caldera_clipmap):game.world.caldera_clipmap.set_camera(game.camera)
	RenderingServer.render_loop_enabled=true
	for i in 5:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	print("ERODED VIEW ",name," result=",image.save_png(output.path_join(name+".png"))," eye=",eye," target=",target," ground=",profile.height(p.x,p.y)," fov=",fov," bridge=",game.world.caldera_clipmap.enabled if is_instance_valid(game.world.caldera_clipmap) else false)
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 4:await physics_frame
	if game.biome!=3:
		for i in 6:game.career.progress.clean_stars[i]=2 if i<3 else 0
		if not game._career_set_stage(3,CareerProgress.Mode.CAREER):quit(3);return
		for i in 4:await physics_frame
	if game.biome!=3:quit(3);return
	game.set_process(false);game.set_physics_process(false)
	for child in game.get_children():
		if child is CanvasLayer:child.hide()
	await snap("01-exact-reported-raised",EYE,AIM,58.0)
	if "--extra-views" in OS.get_cmdline_user_args():
		var original:=CalderaRadialRegion.new();original.configure();original.enable_rugged_geology()
		for i in [0,2,5,7]:
			var p:=original.route_point(float(350+i*160),i,67.0);var q:=original.route_point(float(430+i*160),i,82.0)
			await snap("sector-%d"%i,Vector3(p.x,original.height(p.x,p.y)+24.0,p.y),Vector3(q.x,original.height(q.x,q.y)+5.0,q.y),58.0)
	print("ERODED CAPTURE renderer=",RenderingServer.get_current_rendering_method()," erosion=",game.world.regional_profile is CalderaErodedRegion," stream=",game.world.regional_stream.snapshot())
	game.queue_free();await process_frame;quit()
