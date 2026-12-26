extends SceneTree
# Real legal gameplay, source height post samples, streamed Jolt rays.
var failures:=0
var checks:=0
var g:Node3D
var profile:PitonSurveyRegion
var evidence:=""
var capture:=false
var captured:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(label:String)->void:
	if not capture:return
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty():check(false,"native actual frame "+label);return
	var filename:="%s/%02d-%s.png"%[evidence,captured,label]
	check(image.save_png(filename)==OK,"native actual frame "+label)
	var p:Vector3=g.tire.global_position
	print("PITON FRAME ",JSON.stringify({"file":filename.get_file(),"state":g.state,"position":LabTrace.vec(p),"velocity":LabTrace.vec(g.tire.linear_velocity),"camera":LabTrace.vec(g.camera.global_position),"path_m":g.total_path,"source_coordinate":profile.geographic(Vector2(p.x,p.z)),"absolute_height":profile.absolute_elevation(p.x,p.z),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name()}))
	captured+=1
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			evidence=arg.trim_prefix("--capture-dir=");capture=true
	if capture:DirAccess.make_dir_recursive_absolute(evidence)
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"legal earned Caldera stage loaded")
	await ticks(4)
	check(g.world.regional_profile is PitonSurveyRegion,"explicit real Piton native stage")
	if not g.world.regional_profile is PitonSurveyRegion:quit(1);return
	profile=g.world.regional_profile
	check(profile.loaded,"source manifest and all height/photo byte hashes verified")
	check(profile.dimensions()==Vector2(4480,4480) and profile.fine_spacing_m==1,"4.48km real playable extent, 1m collision grid")
	check(g.world.target_count>30,"normal physical career targets authored independently of route")
	check(g.world.ground_material!=null and g.world.ground_material.shader.resource_path=="res://shaders/piton_survey_ground.gdshader","actual source photo plus separately licensed local material")
	print("PITON SOURCE ",JSON.stringify(profile.source_snapshot()))
	for i in range(1,profile.fields.size()):
		var a:Dictionary=profile.fields[i];var r:Rect2=a.rect;var heights:PackedFloat32Array=a.heights
		var max_error:=0.
		for zz in range(64,449,48):
			for xx in range(64,449,48):
				var p:=r.position+Vector2(xx+.5,zz+.5)*float(a.step)
				max_error=maxf(max_error,absf(profile.absolute_elevation(p.x,p.y)-heights[zz*int(a.n)+xx]))
		check(max_error<.002,"81 exact source interior posts "+str(a.id)+" err="+str(max_error))
		var e:=Vector2(r.position.x,r.get_center().y)
		var dy:=absf(profile.absolute_elevation(e.x-.001,e.y)-profile.absolute_elevation(e.x+.001,e.y))
		check(dy<.05,"continuous real overview/high detail seam "+str(a.id)+" delta="+str(dy))
	# Test actual Jolt shape at nearby source blend, patch and fine tile edges.
	if not capture:
		var positions:Array[Vector2]=[Vector2(-12.2,.3),Vector2(-25.4,15.2),Vector2(-40.8,28.2),Vector2(-41.2,28.2),Vector2(-4.8,27.2),Vector2(-5.2,27.2),Vector2(-22.8,57.8),Vector2(-22.8,58.2)]
		for p in positions:
			var h:float=g.world.surface_fx_height(p.x,p.y)
			g.world.sync_region(Vector3(p.x,h+.5,p.y))
			await ticks(3)
			var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,h+20,p.y),Vector3(p.x,h-20,p.y),1)
			var ray:=g.get_world_3d().direct_space_state.intersect_ray(query)
			var err:=absf(float(ray.position.y)-h) if not ray.is_empty() else INF
			check(not ray.is_empty() and ray.collider==g.world.surface and err<.025,"actual Jolt terrain ray "+str(p)+" delta="+str(err))
		var shape_ok:=true
		for tile in g.world.regional_stream.fine.values():
			var shape:Shape3D=tile.shape.shape
			shape_ok=shape_ok and shape is HeightMapShape3D and shape.map_width==161 and shape.map_depth==161
		check(shape_ok and not g.world.regional_stream.fine.is_empty(),"actual streamed 161x161 Jolt heightmaps")
		g.load_stage(3,true);await ticks(4);profile=g.world.regional_profile
	g._select_tire(5);g.slow_enabled=false
	check(g.aim_slider.min_value==0.0 and g.aim_slider.max_value==360.0,"ordinary full compass launch UI")
	g.aim_slider.value=225.0;g.power_slider.value=g.power_slider.max_value
	var origin:Vector3=g.tire.global_position
	var initial_builds:int=g.world.regional_stream.builds
	if capture:await snap("ready")
	g.launch()
	check(g.state=="RUNNING","actual ordinary career launch")
	var v:Vector3=g.tire.linear_velocity
	check(Vector2(v.x,v.z).normalized().dot(Vector2(-1,1).normalized())>.96,"real launch direction southwest")
	var ground_ticks:=0
	var exited:=false
	var thresholds:=[20.,50.,100.,150.,300.]
	var threshold:=0
	for i in 24000:
		await physics_frame
		var p:Vector3=g.tire.global_position
		if g.tire.get_colliding_bodies().has(g.world.surface):ground_ticks+=1
		if not profile.fields[1].rect.has_point(Vector2(p.x,p.z)):exited=true
		if i%1200==0:print("PITON NATURAL ",JSON.stringify({"time":g.time,"path":g.total_path,"position":LabTrace.vec(p),"speed":g.top_speed,"ground_ticks":ground_ticks,"exit_source_patch":exited}))
		if capture and threshold<thresholds.size() and g.total_path>=thresholds[threshold]:
			await snap("path-%dm"%int(thresholds[threshold]));threshold+=1
		if g.state!="RUNNING" or (g.total_path>=300. and exited and ground_ticks>30):break
	check(ground_ticks>30,"actual tire-ground Jolt contact over legal run")
	check(exited,"natural physical run crosses source patch boundary")
	check(g.total_path>=150.,"actual legal run over at least 150 metres")
	var p:Vector3=g.tire.global_position
	print("PITON NATURAL END ",JSON.stringify({"state":g.state,"duration":g.time,"path":g.total_path,"peak_speed_m_s":g.top_speed,"travel_m":g.distance,"launch_pos":LabTrace.vec(origin),"end_pos":LabTrace.vec(p),"source_drop_m":profile.absolute_elevation(origin.x,origin.z)-profile.absolute_elevation(p.x,p.z),"ground_ticks":ground_ticks,"seam_exited":exited,"hits":g.career_hits.hits.size(),"score":g.stage_score,"heat":g.heat,"initial_builds":initial_builds,"stream":g.world.regional_stream.snapshot()}))
	if capture:
		await snap("actual-end")
		check(captured>=4,"actual multi-point native gameplay capture")
		print("PITON NATIVE CAPTURE ",captured)
	print("PITON GAMEPLAY QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures else 0)
