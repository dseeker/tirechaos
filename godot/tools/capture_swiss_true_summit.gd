extends SceneTree
## Actual game frame of optional true 2841m radial summit, no visual mockup.
func _initialize()->void:call_deferred("run")
func run()->void:
	var runtime:=CareerRuntime.new();runtime.read_only=true
	for i in 4:runtime.progress.clean_stars[i]=2;runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="suv";runtime.selected_id="suv";set_meta("swiss_stage_runtime",runtime)
	var game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	game.select_release(3);game.heading=90.;game.power=14.
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	var path:=OS.get_cmdline_user_args()[0];var err:=root.get_texture().get_image().save_png(path)
	print("capture actual true summit ",err," path=",path);quit(err)
