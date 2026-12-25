extends SceneTree
## Native actual gameplay capture, no replacement camera or synthetic FX.
## Fresh child bicycle summit roll, then explicit local physical dirt roll.
var g:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func frame(name:String,frames:int=5)->void:
	RenderingServer.render_loop_enabled=true
	for i in frames:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	print("TERRAIN VIEW ",name," size=",image.get_size()," err=",image.save_png(output.path_join(name+".png")))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	await ticks(7)
	g.launch()
	for i in 500:
		await physics_frame
		if g.terrain_fx.live and g.terrain_fx.active_surface=="GRASS":break
	if g.terrain_fx.live:await frame("01-real-grass-ejecta",12)
	for i in 400:
		await physics_frame
		if not g.last_career_prop_impact.is_empty():break
	if not g.last_career_prop_impact.is_empty():await frame("02-real-carton-impact",12)
	# Explicit approach to a query-confirmed real mud patch; no force/score
	# or scene substitution. Keep same live stage to bound renderer memory.
	if g.state=="RUNNING":
		var site:=Vector2(INF,INF)
		for x in range(12,80,2):
			for z in range(-43,44,2):
				if g.world.surface_kind(x,z)=="DIRT" and g.world.surface_kind(x+1.5,z)=="DIRT" and g.world.normal_at(x,z).y>.86:
					site=Vector2(x,z);break
			if site.is_finite():break
		if site.is_finite():
			var spec:Dictionary=g.effective_spec()
			g.tire.global_position=Vector3(site.x,CareerLaunchProfile.seated_y(g.world,site.x,site.y,spec,0),site.y)
			g.tire.rotation=Vector3.ZERO
			g.tire.linear_velocity=Vector3.RIGHT.slide(g.world.normal_at(site.x,site.y)).normalized()*8
			g.tire.angular_velocity=Vector3(0,0,-CareerLaunchProfile.launch_spin(8,spec.radius))
			g.slow_time=0.0
			for i in 160:
				await physics_frame
				if g.terrain_fx.live and g.terrain_fx.active_surface=="DIRT":break
			if g.terrain_fx.live and g.terrain_fx.active_surface=="DIRT":await frame("03-real-dirt-ejecta",16)
	quit()
