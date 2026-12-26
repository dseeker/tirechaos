extends SceneTree
# Capture two separately built actual stages with exactly the same base DEM
# camera coordinates. Never swap live physical source; full flag is optional.
# Run once with original pilot, once adding --swiss-survey-detail-full.
const SITES:=[
	# Actual verified 2m residual hotspots inside the existing camera regions,
	# sampled on native source posts and outside all 42 pilot coverage chunks.
	{"id":"01-southwest-cliff","point":Vector2(-2974,3708),"offset":Vector3(-60,45,75),"source_delta":12.80,"target_lift":25.0},
	{"id":"02-west-ridge","point":Vector2(-4016,844),"offset":Vector3(-80,55,-100),"source_delta":17.56,"target_lift":30.0},
	{"id":"03-southern-steep-cut","point":Vector2(-2962,4448),"offset":Vector3(-30,60,-160),"source_delta":16.65,"target_lift":27.0},
	{"id":"04-northeast-crag","point":Vector2(1254,-1864),"offset":Vector3(80,60,-45),"source_delta":12.88,"target_lift":23.0},
	{"id":"05-east-valley","point":Vector2(4616,338),"offset":Vector3(-75,45,100),"source_delta":-1.15,"target_lift":5.0}
]
var game:Node3D
var out:=""
var full:=false
func _initialize()->void:call_deferred("_run")
func _pose(shot:Dictionary)->void:
	var p:Vector2=shot.point
	var base_y:float=SwissTerrain.DEM.height(p.x,p.y)
	var target:=Vector3(p.x,base_y+float(shot.target_lift),p.y)
	var eye:Vector3=target+shot.offset
	# Base source only determines camera; true detail state must not change
	# eye or aim, otherwise visual comparison would conflate camera position.
	eye.y=maxf(eye.y,SwissTerrain.DEM.height(eye.x,eye.z)+30.)
	var actual_ground:=Vector3(p.x,game.world.height(p.x,p.y),p.y)
	game.world.request_chunks(actual_ground)
	game.landmarks.sync(actual_ground)
	var micro:Vector2i=game.world.survey_detail.micro_at(p)
	var active:bool=game.world.survey_detail.active.has(micro)
	if full!=active:
		printerr("Unexpected full/pilot local source state ",shot.id," full=",full," active=",active);quit(2);return
	var actual_delta:float=game.world.height(p.x,p.y)-base_y
	var expected_delta:float=float(shot.source_delta) if full else 0.0
	if absf(actual_delta-expected_delta)>.01:
		printerr("Actual source height disagrees with pinned matched-site residual ",shot.id," actual=",actual_delta," expected=",expected_delta);quit(2);return
	if eye.y<game.world.height(eye.x,eye.z)+5.:
		printerr("Matched camera intersects actual terrain ",shot.id);quit(3);return
	game.director.position=eye;game.director.look_at(target);game.director.fov=58.
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var label:="full" if full else "pilot"
	var err:=im.save_png(out.path_join(shot.id+"-"+label+".png"))
	print("SWISS FULL SOURCE VIEW ",shot.id,"-",label," save=",err," camera=",game.director.position," fov=",game.director.fov," target=",target," actual_2m=",active," measured_source_delta_m=",actual_delta," detail=",game.world.detail_snapshot())
	if err!=OK:quit(4)
	RenderingServer.render_loop_enabled=false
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
	for i in 3:await physics_frame
	if game.world.survey_detail==null:quit(2);return
	full=game.world.survey_detail.full_coverage_enabled
	if "--swiss-survey-detail-full" in OS.get_cmdline_user_args() and not full:printerr("Full source archive explicitly requested but unavailable");quit(2);return
	game.set_process(false);game.set_physics_process(false)
	game.director.set_process(false);game.director.set_physics_process(false)
	for c in game.get_children():
		if c is CanvasLayer:c.visible=false
	print("SWISS FULL SOURCE actual renderer=",RenderingServer.get_current_rendering_method()," adapter=",RenderingServer.get_video_adapter_name()," full=",full)
	for shot in SITES:await _pose(shot)
	quit()
