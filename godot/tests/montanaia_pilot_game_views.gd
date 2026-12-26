extends SceneTree
## Actual ordinary READY and motion frames, no camera relocation or fake motion.
var g:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func snap(label:String)->void:
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("MONTANAIA NATIVE ",label," save=",im.save_png(output.path_join(label+".png"))," renderer=",RenderingServer.get_current_rendering_method()," tire=",g.tire.global_position," state=",g.state," path_m=",g.total_path," score=",g.stage_score)
	RenderingServer.render_loop_enabled=false
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(3);return
	for i in 4:await physics_frame
	if not g.world.regional_profile is MontanaiaPilotTerrain:quit(4);return
	g._select_tire(3)
	g.slow_enabled=false;g.aim_slider.value=162.5;g.power_slider.value=g.power_slider.max_value
	for i in 4:await physics_frame
	await snap("01-ready")
	g.launch()
	for i in 420:
		await physics_frame
		if g.state!="RUNNING":break
	await snap("02-motion")
	g.queue_free();await process_frame
	RenderingServer.render_loop_enabled=true
	await RenderingServer.frame_post_draw
	quit(0)
