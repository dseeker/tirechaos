extends SceneTree
## Actual long course normal controls and natural default release. Camera
## images come from actual viewport; no scene or path edits.
var lab:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	print("INDUSTRIAL VIEW ",name," size=",image.get_size()," err=",image.save_png(output.path_join(name+".png")))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	lab=load("res://scenes/tire_lab.tscn").instantiate();root.add_child(lab)
	await ticks(120)
	await snap("01-industrial-launch-gantry")
	lab.launch()
	for i in 9000:
		await physics_frame
		if not lab.active or lab.section>=1:break
	if lab.active:await snap("02-container-terraces-rolling")
	for i in 9000:
		await physics_frame
		if not lab.active or lab.section>=2:break
	if lab.active:await snap("03-salvage-works-rolling")
	for i in 9000:
		await physics_frame
		if not lab.active or lab.section>=3:break
	if lab.active:await snap("04-quarry-transfer-rolling")
	for i in 9000:
		await physics_frame
		if not lab.active or lab.section>=4:break
	if lab.active:await snap("05-lower-dockyard-rolling")
	for i in 9000:
		await physics_frame
		if not lab.active:break
	await snap("06-actual-rest-result")
	print("INDUSTRIAL VIEW RESULT path=",lab.path_m," time=",lab.elapsed," hits=",lab.knocked," reason=",lab.run_reason)
	if "--alternate-dock" in OS.get_cmdline_user_args() and lab.section<4:
		lab.reset_trial()
		lab.sliders["Aim (degrees)"].value=6.0
		lab.sliders["Launch speed (m/s)"].value=10.0
		await ticks(80)
		lab.launch()
		for i in 12000:
			await physics_frame
			if not lab.active or lab.section>=4:break
		if lab.active and lab.section==4:await snap("05-lower-dockyard-alternate-natural")
		for i in 9000:
			await physics_frame
			if not lab.active:break
		print("INDUSTRIAL ALTERNATE RESULT path=",lab.path_m," time=",lab.elapsed," hits=",lab.knocked," section=",lab.section," reason=",lab.run_reason)
	# Honest separate inspection of the real lower-dock environment even
	# if the particular native natural throw physically ended earlier.
	if "--dock-inspection" in OS.get_cmdline_user_args():
		paused=true
		for layer in lab.find_children("*","CanvasLayer",true,false):layer.visible=false
		var camera:Camera3D=lab.camera
		camera.global_position=Vector3(235,lab.arena.surface_height(235,-12)+5.8,-12)
		camera.look_at(Vector3(268,lab.arena.surface_height(268,0)+1.4,0));camera.fov=64
		await snap("05-lower-dockyard-environment-inspection")
		paused=false
	RenderingServer.render_loop_enabled=true
	quit()
