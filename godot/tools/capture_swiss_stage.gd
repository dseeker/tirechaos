extends SceneTree
## Software render capture of real stage fixture, no mockup. No profile writes.
func _initialize()->void:call_deferred("run")
func run()->void:
	var game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	var p:=CareerProgress.new()
	for i in 4:p.clean_stars[i]=2;p.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	p.selected_tire="suv";game.use_profile(p,CareerProgress.Mode.CAREER,true)
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	var out:=OS.get_cmdline_user_args()[0]
	print("capture summit ",root.get_texture().get_image().save_png(out+"/swiss-summit.png"))
	game.set_process(false)
	var w:SwissTerrain=game.world;var q:=w.summit_position();var east:=w.local_from_lv95(SwissTerrain.VALLEYS[0].lv95)
	game.director.position=q+Vector3.UP*9.0;game.director.fov=22.0;game.director.look_at(Vector3(east.x,w.height(east.x,east.y)+18,east.y));game.hud.hide();game.controls.hide();game.tire_picker.hide()
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw;print("capture valley ",root.get_texture().get_image().save_png(out+"/swiss-east-valley.png"))
	# Separate close-up authored village on the actual terrain. No claim a tire
	# reached this position; it's an art review vantage point.
	var focus:=Vector3(east.x,w.height(east.x,east.y)+5,east.y);w.request_chunks(focus);game.landmarks.sync(focus)
	game.director.position=focus+Vector3(-70,44,-65);game.director.fov=46.0;game.director.look_at(focus)
	for i in 5:await process_frame
	await RenderingServer.frame_post_draw;print("capture village ",root.get_texture().get_image().save_png(out+"/swiss-village-review.png"))
	quit()
