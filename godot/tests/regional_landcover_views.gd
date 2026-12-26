extends SceneTree
const CareerRuntimeProfile=preload("res://scripts/career_runtime.gd")
## Matched real stage camera inspections at three geographic sites per map.
## No physics or terrain changes; in headless mode also proves normal scene binding.
var output:="/tmp/landcover-views"
var headless:=false
func _initialize()->void:call_deferred("run")
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	headless=DisplayServer.get_name()=="headless"
	DirAccess.make_dir_recursive_absolute(output)
	if not headless:RenderingServer.render_loop_enabled=false
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	await physics_frame
	var legacy:bool=not "--regional-landcover-art" in OS.get_cmdline_user_args() or "--regional-legacy-material" in OS.get_cmdline_user_args()
	var failures:=0
	# Prior unlock only in this inspection fixture; no current run score injected.
	g.career.progress.clean_stars[0]=2
	for stage in 2:
		if stage!=g.biome and not g._career_set_stage(stage,CareerRuntimeProfile.Progress.Mode.PRACTICE):quit(1);return
		for k in 3:await physics_frame
		var p:RegionalTerrainScale=g.world.regional_profile
		var mat:ShaderMaterial=g.world.ground_material
		if p==null or mat==null:quit(1);return
		var correct:bool=mat.shader.resource_path.contains("regional_landcover")!=legacy
		if not correct:failures+=1
		print("LANDCOVER ACTUAL WORLD stage=",stage," shader=",mat.shader.resource_path," regional=",p.dimensions()," physical_tiles=",g.world.regional_stream.fine.size()," binding=",correct)
		if headless:continue
		g.set_process(false);g.set_physics_process(false)
		for child in g.get_children():
			if child is CanvasLayer:child.hide()
		var cam:=Camera3D.new();g.add_child(cam);cam.current=true
		cam.fov=60;cam.near=.15;cam.far=8000.0
		var sites:Array[Vector2]=[Vector2(35,-25),Vector2(p.finish_x*.44,p.maximum.y*.37),Vector2(p.finish_x*.87,p.minimum.y*.48)]
		for k in sites.size():
			var q:=sites[k];var point:=Vector3(q.x,p.height(q.x,q.y),q.y)
			g.world.sync_region(point,Vector3.ZERO)
			var look:=q+Vector2(80,30 if k==1 else -18)
			cam.global_position=point+Vector3(-11,6 if k==0 else (18 if k==1 else 28),-7)
			cam.look_at(Vector3(look.x,p.height(look.x,look.y)+3,look.y))
			RenderingServer.render_loop_enabled=true
			for j in 2:
				await process_frame;await RenderingServer.frame_post_draw
			var path:=output.path_join("stage%d-site%d.png"%[stage,k])
			var im:=root.get_texture().get_image()
			print("LANDCOVER CAPTURE ",path," result=",im.save_png(path)," camera=",cam.global_position," look=",look," size=",im.get_size())
			RenderingServer.render_loop_enabled=false
		cam.queue_free()
	print("LANDCOVER WORLD QA failures=",failures)
	quit(failures)
