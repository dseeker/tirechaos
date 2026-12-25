extends SceneTree
# Software-native technical evidence: actual world meshes, staged matching
# camera, not an ordinary run or claim of hardware Forward+ quality.
const Runtime=preload("res://scripts/career_runtime.gd")
const Ledger=preload("res://scripts/career_hit_ledger.gd")
func _initialize()->void:
	RenderingServer.set_debug_generate_wireframes(true)
	call_deferred("run")
func frames(n:int)->void:
	for i in n:await process_frame
func snap(path:String)->void:
	await frames(4)
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	print("NATIVE DENSITY ",path," size=",img.get_size()," save=",img.save_png(path))
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	await frames(5)
	var progress:Runtime.Progress=g.career.progress
	for stage in 2:
		var result:=progress.begin_attempt(stage,"child_bike",Runtime.Progress.Mode.CAREER)
		progress.finish_attempt(result.serial,ceili(Runtime.Progress.target_for(stage)*1.15),true,"RUN COMPLETE",Ledger.hit_goal_for(stage))
	if not g._career_set_stage(2,Runtime.Progress.Mode.CAREER):quit(1);return
	await frames(5)
	g.paused=true
	var p:RegionalTerrainScale=g.world.regional_profile
	var label:="dense" if p.dense_geometry else "base"
	var point:=Vector3(76,p.height(76,-112),-112)
	g.world.sync_region(point,Vector3.ZERO)
	var cam:=Camera3D.new();g.add_child(cam);cam.current=true
	cam.fov=52;cam.near=.1;cam.far=8000
	cam.global_position=point+Vector3(-10,14,9)
	cam.look_at(point+Vector3(10,-2,-8),Vector3.UP)
	# Hide only HUD canvas to compare identical mesh view. No alteration to
	# terrain or props, and camera position is explicitly staged.
	for child in g.get_children():
		if child is CanvasLayer:child.hide()
	await snap("/tmp/density-"+label+"-terrain.png")
	root.debug_draw=Viewport.DEBUG_DRAW_WIREFRAME
	await snap("/tmp/density-"+label+"-wire.png")
	print("NATIVE DENSITY STREAM ",JSON.stringify(g.world.regional_stream.snapshot()))
	quit()
