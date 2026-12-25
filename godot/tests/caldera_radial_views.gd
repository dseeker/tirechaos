extends SceneTree
# Actual native game views. Camera reframing only; crater contact arises
# from an ordinary eastward compass launch, never body placement.
var g:Node3D
var out:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String,at:Vector3,target:Vector3,fov:float)->void:
	g.set_process(false)
	g.camera.position=at;g.camera.look_at(target);g.camera.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CALDERA RADIAL CAPTURE ",name," save=",im.save_png(out.path_join(name+".png"))," position=",LabTrace.vec(g.tire.position)," heat=",g.heat," path=",g.total_path)
	RenderingServer.render_loop_enabled=false
	g.set_process(true)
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
	# Record real instantiated renderer settings, not just expected config.
	var terrain_casters:=0
	var terrain_receivers:=0
	for tile in g.world.regional_stream.fine.values():
		var mesh:MeshInstance3D=tile.visual
		if mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:terrain_receivers+=1
		else:terrain_casters+=1
	print("CALDERA SHADOW MODE method=",RenderingServer.get_current_rendering_method()," terrain_casters=",terrain_casters," terrain_noncasters=",terrain_receivers)
	if is_instance_valid(g.world.caldera_rock_landscape):
		print("CALDERA VISIBLE GEOLOGY ",JSON.stringify(g.world.caldera_rock_landscape.snapshot()))
	var start:Vector3=g.tire.position
	await snap("01-crater-rim-and-valleys",start+Vector3(-65,75,95),Vector3(50.0,start.y-55.0,0),58.0)
	await snap("02-rim-release",start+Vector3(-2.2,1.8,2.4),start+Vector3(14,-6,0),60.0)
	if "--detail-view" in OS.get_cmdline_user_args() and is_instance_valid(g.world.caldera_rock_landscape):
		# Actual rock detail inspection, camera only; never move tire or
		# collision geometry. Wide and tire-release images remain matched.
		var selected:Dictionary={}
		for d in g.world.caldera_rock_landscape.placements:
			if d.kind=="inner_fracture" and d.p.x>35.0:
				selected=d;break
		if not selected.is_empty():
			var b:StaticBody3D=selected.body
			var rock:MeshInstance3D=selected.visual
			var focus:Vector3=rock.global_transform*rock.mesh.get_aabb().get_center()
			var eye:Vector3=focus+b.global_basis.z*(selected.radius*1.7+3.0)+b.global_basis.x*selected.radius*.48+Vector3.UP*2.0
			eye.y=maxf(eye.y,g.world.surface_fx_height(eye.x,eye.z)+2.0)
			print("CALDERA DETAIL CAMERA eye=",LabTrace.vec(eye)," focus=",LabTrace.vec(focus)," rock=",b.name)
			await snap("04-actual-crag-detail",eye,focus,58.0)

	g.aim_slider.value=90.0;g.power_slider.value=g.power_slider.max_value;g.launch()
	for i in 1800:
		await physics_frame
		if g.state!="RUNNING" or g.heat>.12:break
	var p:Vector3=g.tire.position
	await snap("03-actual-inward-run",p+Vector3(-3.3,1.5,2.6),p+Vector3(1,.25,0),52.0)
	quit()
