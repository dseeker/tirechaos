extends SceneTree
# Matched actual stage views, toggling only orthophoto macro tint.
# Uses real SwissTerrain, landmarks, actual terrain mesh and unchanged light.
const Photo=preload("res://scripts/swiss/swiss_photo_macro.gd")
var game:Node3D
var out:=""
var low_resolution:=false
func _initialize()->void:call_deferred("_run")
func _capture(label:String,enabled:bool)->void:
	var configured:bool=Photo.configure(game.world.visual_material,enabled,low_resolution)
	if configured!=enabled:
		printerr("PHOTO CONFIGURATION FAILED ",label);quit(2);return
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var err:=im.save_png(out.path_join(label+".png"))
	print("SWISS PHOTO VIEW ",label," save=",err," camera=",game.director.position," fov=",game.director.fov," photo=",enabled)
	if err!=OK:quit(3)
	RenderingServer.render_loop_enabled=false
func _pair(label:String,q:Vector2,offset:Vector3,target:Vector3,fov:float)->void:
	var ground:=Vector3(q.x,game.world.height(q.x,q.y),q.y)
	game.world.request_chunks(ground);game.landmarks.sync(ground)
	var eye:=ground+offset
	eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+maxf(2.0,offset.y*.22))
	game.director.position=eye;game.director.look_at(target);game.director.fov=fov
	print("PHOTO VIEW MATCH ",label," ground=",ground," target=",target," eye=",eye," fov=",fov)
	await _capture(label+"-before",false)
	await _capture(label+"-after",true)
func _run()->void:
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
	# Camera and tire remain frozen; no scoring profile writes or staged motion.
	game.set_process(false);game.set_physics_process(false)
	game.director.set_process(false);game.director.set_physics_process(false)
	for c in game.get_children():
		if c is CanvasLayer:c.visible=false
	low_resolution=WebProfile.compatibility()
	print("SWISS PHOTO actual method=",RenderingServer.get_current_rendering_method()," adapter=",RenderingServer.get_video_adapter_name()," driver=",DisplayServer.get_name()," physical_units=",ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units")," lowres=",low_resolution)
	var summit:=Vector2(SwissTerrain.TRUE_SUMMIT_M)
	var east:Vector2=game.world.local_from_lv95(SwissTerrain.VALLEYS[4].lv95)
	var east_church:=Vector3(east.x,game.world.height(east.x,east.y)+22,east.y)
	await _pair("01-summit-east-valley",summit,Vector3(0,22,0),east_church,62.)
	var middle:=Vector2(-2960,3680)
	var rock:=Vector3(middle.x,game.world.height(middle.x,middle.y)+7,middle.y)
	await _pair("02-southwest-rock-snowline",middle,Vector3(-60,45,75),rock,58.)
	await _pair("03-bergwinkel-valley",east,Vector3(-70,40,80),east_church-Vector3.UP*13,57.)
	var north:Vector2=game.world.local_from_lv95(SwissTerrain.VALLEYS[1].lv95)
	var forest:=Vector3(north.x,game.world.height(north.x,north.y)+12,north.y)
	await _pair("04-north-forest-valley",north,Vector3(60,45,-80),forest,58.)
	var near:=Vector2(-400,460)
	var target:=Vector3(near.x+20,game.world.height(near.x+20,near.y)+1.2,near.y)
	await _pair("05-near-ground-contact",near,Vector3(-6,4,0),target,65.)
	quit()
