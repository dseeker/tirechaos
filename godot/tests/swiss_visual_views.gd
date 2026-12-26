extends SceneTree
# Original and calibrated materials/light, exact same actual surveyed terrain,
# staged camera positions (no fabricated tire path or terrain change).
var game:Node3D
var out:=""
func _initialize()->void:call_deferred("run")
func shot(label:String,q:Vector2,offset:Vector3,target:Vector3,fov:float)->void:
	var ground:Vector3=Vector3(q.x,game.world.height(q.x,q.y),q.y)
	game.world.request_chunks(ground);game.landmarks.sync(ground)
	if is_instance_valid(game.terrain3d_visual):game.terrain3d_visual.sync(ground);game.terrain3d_visual.set_camera(game.director)
	var eye:=ground+offset
	eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+12.0)
	game.director.position=eye;game.director.look_at(target);game.director.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("SWISS VISUAL CAPTURE ",label," save=",im.save_png(out.path_join(label+".png"))," subject sample ",ground," altitude ",game.world.altitude_m(ground.y)," camera ",eye," target ",target)
	RenderingServer.render_loop_enabled=false
func views(prefix:String)->void:
	var summit:=Vector2(SwissTerrain.TRUE_SUMMIT_M)
	var east:Vector2=game.world.local_from_lv95(SwissTerrain.VALLEYS[4].lv95)
	var east_church:=Vector3(east.x,game.world.height(east.x,east.y)+22,east.y)
	await shot(prefix+"-01-summit-east-valley",summit,Vector3(0,22,0),east_church,62.)
	# Actual 80m survey QA sample in southwest bearing, 2206m, steep rock.
	var middle:=Vector2(-2960,3680)
	var rock:=Vector3(middle.x,game.world.height(middle.x,middle.y)+7,middle.y)
	await shot(prefix+"-02-southwest-rock-snowline",middle,Vector3(-60,45,75),rock,58.)
	# Actual authored Bergwinkel village on surveyed foothill; exact existing
	# structures/foundations and near tree placement, no artificial scene.
	await shot(prefix+"-03-bergwinkel-valley",east,Vector3(-70,40,80),east_church-Vector3.UP*13,57.)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var runtime:=CareerRuntime.new();runtime.read_only=true
	for i in 4:runtime.progress.clean_stars[i]=2;runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="suv";runtime.selected_id="suv";set_meta("swiss_stage_runtime",runtime)
	game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	game.select_release(3);game.heading=90.;game.power=14.
	for i in 3:await physics_frame
	game.set_process(false);game.set_physics_process(false)
	for c in game.get_children():
		if c is CanvasLayer:c.visible=false
	await views("before")
	var en:WorldEnvironment;var sun:DirectionalLight3D
	for c in game.get_children():
		if c is WorldEnvironment:en=c
		if c is DirectionalLight3D:sun=c
	if en==null or sun==null:quit(3);return
	var camera:=CameraAttributesPhysical.new()
	SwissVisualCalibration.apply(en,sun,camera,WebProfile.compatibility(),bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)))
	game.world.visual_material.set_shader_parameter("swiss_visual_grade",true)
	if is_instance_valid(game.terrain3d_visual) and game.terrain3d_visual.enabled:game.terrain3d_visual.terrain.material.set_shader_param("swiss_visual_grade",true)
	print("SWISS VISUAL actual Compatibility=",WebProfile.compatibility()," physical_units=",ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units")," plugin=",is_instance_valid(game.terrain3d_visual) and game.terrain3d_visual.enabled)
	await views("after")
	quit()
