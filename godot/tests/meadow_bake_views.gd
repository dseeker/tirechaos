extends SceneTree
# Actual game scene, exact camera / actors / lighting, only art layer swapped.
var out:="/tmp/meadow-bake-native"
var failed:=0
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	call_deferred("run")
func capture(name:String,art:IrishMeadowArt)->void:
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var err:=FAILED if image==null else image.save_png(out.path_join(name+".png"))
	if err!=OK:failed+=1
	print("SCATTER VIEW ",name," error=",err," size=",image.get_size() if image!=null else Vector2i.ZERO," authored=",art.instances," nodes=",art.cells.size()," resident=",art.baked_live_instances," tri=",art.baked_live_triangles," draws=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," primitives=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	RenderingServer.render_loop_enabled=false
func freeze_wind(art:IrishMeadowArt,p:Vector3)->void:
	for m in art.materials:
		m.set_shader_parameter("wind_clock",0.0)
		m.set_shader_parameter("tire_position",p)
		m.set_shader_parameter("tire_motion",0.0)
func run()->void:
	if DisplayServer.get_name()=="headless":quit(1);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var game:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 5:await physics_frame
	var world:MountainWorld=game.world
	var baseline:IrishMeadowArt=world.irish_meadow
	if baseline.baked_plan!=null:push_error("use --scatter-live for baseline");quit(1);return
	var p:=game.tire.global_position as Vector3
	paused=true
	var camera:Camera3D=game.camera
	var saved:=camera.global_transform
	freeze_wind(baseline,p)
	await capture("01-ready-before",baseline)
	var plan:=load("res://assets/irish_surface/meadow_bake_web.res") as MeadowScatterBake
	# Choose a real taller grass patch in the baked candidate, then photograph
	# exactly that world-space pose with both original and new vegetation.
	var samples: Array[Vector2]=[]
	for cell in plan.cells:
		var records:PackedFloat32Array=plan.cells[cell]
		for i in range(0,records.size(),MeadowScatterBake.STRIDE):
			var q:=Vector2(records[i+1],records[i+3])
			if q.x>=-8.0 and q.x<=24.0 and absf(q.y)<16.0 and int(records[i])>=plan.catalog[0]:
				samples.append(q)
	var focus:=Vector2(3,1)
	var best:=-1
	for q in samples:
		var nearby:=0
		for other in samples:
			if q.distance_to(other)<3.0:nearby+=1
		if nearby>best:focus=q;best=nearby
	var eye:=focus+Vector2(-.9,-1.25)
	camera.global_position=Vector3(eye.x,world.height(eye.x,eye.y)+.27,eye.y)
	camera.look_at(Vector3(focus.x+.4,world.height(focus.x+.4,focus.y+.4)+.14,focus.y+.4))
	var close:=camera.global_transform
	var layers:Array[CanvasLayer]=[]
	for child in game.get_children():
		if child is CanvasLayer and child.visible:layers.append(child);child.visible=false
	await capture("02-ground-before",baseline)
	var baked:=IrishMeadowArt.new();world.add_child(baked)
	if not baked.build_baked(world,plan,"web",camera.global_position):push_error("actual baked plan mismatch");quit(1);return
	world.irish_meadow=baked
	world.remove_child(baseline)
	baseline.queue_free()
	freeze_wind(baked,p)
	camera.global_transform=close;baked.sync_baked(camera.global_position)
	await capture("03-ground-after",baked)
	for layer in layers:layer.visible=true
	camera.global_transform=saved;baked.sync_baked(camera.global_position)
	await capture("04-ready-after",baked)
	quit(failed)
