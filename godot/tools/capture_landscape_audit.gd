extends SceneTree
## Actual game scene visual audit; only camera and HUD visibility are changed.
## Eligibility is an isolated in-memory screenshot fixture, never scored or saved.
var output: String
var stage := 0
var game: Node3D
var cam: Camera3D
const NAMES := ["Irish-Meadows", "Highland", "Dolomite", "Caldera", "Swiss-Alps", "Everest"]
func _initialize() -> void: call_deferred("run")
func ticks(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame
func hide_canvas(node: Node) -> void:
	if node is CanvasLayer: node.visible=false
	for c in node.get_children(): hide_canvas(c)
func snap(name: String) -> void:
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := output.path_join("%02d-%s-%s.png" % [stage+1,NAMES[stage],name])
	print("LANDSCAPE CAPTURE ",path," result=",image.save_png(path)," size=",image.get_size())
	RenderingServer.render_loop_enabled=false
func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--audit-stage="): stage=clampi(arg.trim_prefix("--audit-stage=").to_int(),0,5)
		if arg.begins_with("--capture-dir="): output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	root.msaa_3d=Viewport.MSAA_2X
	if stage<=3:
		game=load("res://scenes/descent_next_gen.tscn").instantiate()
		root.add_child(game)
		await ticks(4)
		for i in range(stage):
			game.career.progress.clean_stars[i]=2
			game.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
		if stage>0:
			if not game._career_set_stage(stage,CareerProgress.Mode.CAREER): push_error("audit stage unavailable");quit(3);return
		await ticks(5)
		cam=game.camera
	else:
		var runtime:=CareerRuntime.new()
		runtime.read_only=true
		for i in range(stage):
			runtime.progress.clean_stars[i]=2
			runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
		runtime.progress.selected_tire="suv" if stage==4 else "tractor"
		runtime.selected_id=runtime.progress.selected_tire
		set_meta("swiss_stage_runtime" if stage==4 else "everest_stage_runtime",runtime)
		game=load("res://scenes/swiss_nextgen_stage.tscn" if stage==4 else "res://scenes/everest_nextgen_stage.tscn").instantiate()
		root.add_child(game)
		await ticks(5)
		if stage==4: game.select_release(3)
		await ticks(5)
		cam=game.director
	if not is_instance_valid(game.tire) or not is_instance_valid(cam): push_error("audit tire/camera missing");quit(4);return
	var p:Vector3=game.tire.global_position
	var radius:float=game.radius if stage>=4 else float(game.effective_spec().radius)
	print("LANDSCAPE ACTUAL ",NAMES[stage]," tire=",p," radius=",radius," scene=",game.scene_file_path)
	# Capture only the parked/ready game state, not a fictional run.
	game.set_process(false)
	game.set_physics_process(false)
	cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	hide_canvas(root)
	var distance:float=33.0 if stage<=1 else 48.0 if stage<=3 else 62.0
	var eye:=p+Vector3(-distance*.55,distance*.50,distance*.25)
	eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+distance*.32)
	var look:=p+Vector3(distance*4.8,0,0)
	look.y=game.world.height(look.x,look.z)+distance*.13
	cam.global_position=eye;cam.look_at(look);cam.fov=65.0;cam.far=15000.0 if stage>=4 else 8000.0
	await snap("wide")
	var near_distance:=maxf(2.4,radius*3.1)
	eye=p+Vector3(-near_distance*.72,near_distance*.42,near_distance*.75)
	eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+.68)
	look=p+Vector3(near_distance*.36,0,0)
	cam.global_position=eye;cam.look_at(look);cam.fov=63.0
	await snap("close")
	quit()
