extends SceneTree
# Matched native screenshots of actual instantiated game terrain/materials.
# Staged camera and tile residency only; not a natural gameplay frame.
var g:Node3D
var out:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String,at:Vector3,target:Vector3,fov:float)->void:
	g.set_process(false)
	g.set_physics_process(false)
	g.camera.position=at;g.camera.look_at(target);g.camera.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 5:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CALDERA RUGGED CAPTURE ",name," save=",im.save_png(out.path_join(name+".png"))," camera=",LabTrace.vec(at)," target=",LabTrace.vec(target))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(2);return
	await ticks(4);g._select_tire(5);g.slow_enabled=false
	for child in g.get_children():
		if child is CanvasLayer:child.hide()
	var base:=CalderaRadialRegion.new()
	base.configure();base.enable_dense_geometry();base.rugged_geology=false
	var live:CalderaRadialRegion=g.world.regional_profile as CalderaRadialRegion
	var start:=Vector3(-12,base.height(-12,0)+g.effective_spec().radius,0)
	await snap("01-crater-rim-and-eroded-walls",start+Vector3(-65,75,95),Vector3(50.0,start.y-55.0,0),58.0)
	var c:=base.route_point(180.0,6,78.0)
	var dest:=base.route_point(340.0,6,110.0)
	var at:=Vector3(c.x,base.height(c.x,c.y)+26.0,c.y)
	var look:=Vector3(dest.x,base.height(dest.x,dest.y)+3.0,dest.y)
	# Exact same tile focus and same absolute camera pose on both variants.
	g.world.sync_region(Vector3(c.x,live.height(c.x,c.y),c.y),Vector3.ZERO)
	await snap("02-rugged-outer-flow-and-eroded-flanks",at,look,58.0)
	var c2:=base.route_point(310.0,5,85.0)
	var dest2:=base.route_point(350.0,5,98.0)
	g.world.sync_region(Vector3(c2.x,live.height(c2.x,c2.y),c2.y),Vector3.ZERO)
	await snap("03-cooling-basalt-ledges-and-scree",Vector3(c2.x,base.height(c2.x,c2.y)+13.0,c2.y),Vector3(dest2.x,base.height(dest2.x,dest2.y)+3.0,dest2.y),55.0)
	print("CALDERA RUGGED NATIVE method=",RenderingServer.get_current_rendering_method()," rugged=",live.rugged_geology," stream=",JSON.stringify(g.world.regional_stream.snapshot()))
	quit()
