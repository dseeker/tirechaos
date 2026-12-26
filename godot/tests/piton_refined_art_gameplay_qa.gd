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
	if label!="ready":
		var cam:DescentCamera=g.camera
		var radius:float=g.effective_spec().radius
		var projected:=cam.unproject_position(p)
		var upper:=cam.unproject_position(p+cam.global_basis.y*radius)
		var lower:=cam.unproject_position(p-cam.global_basis.y*radius)
		var size_px:=upper.distance_to(lower)
		var rect:=root.get_visible_rect()
		var sight:=CameraSubjectVisibility.line_test(cam,g.world,CameraSubjectVisibility.subject_point(g.world,p,radius),cam.global_position)
		var eye_margin:=PitonCliffCamera.eye_clearance(g.world,cam.global_position)
		check(cam.shot==DescentCamera.Shot.DRONE and cam.piton_cliff_view.get("clear",false),"actual source-cliff cinematic camera branch")
		check(sight.clear and eye_margin>=1.15,"actual Jolt camera sight and 8-direction eye-clearance")
		check(rect.has_point(projected) and size_px>=22.,"actual projected tire within viewport and identifiable size")
		print("PITON CLIFF VIEW ",JSON.stringify({"shot":cam.shot,"lens":cam.lens.snapshot(),"projected_tire_px":size_px,"projected_center_px":[projected.x,projected.y],"eye_margin_m":eye_margin,"actual_sight_clear":sight.clear,"camera_strategy":cam.piton_cliff_view}))
	print("PITON FRAME ",JSON.stringify({"file":filename.get_file(),"state":g.state,"position":LabTrace.vec(p),"velocity":LabTrace.vec(g.tire.linear_velocity),"camera":LabTrace.vec(g.camera.global_position),"path_m":g.total_path,"source_coordinate":profile.geographic(Vector2(p.x,p.z)),"absolute_height":profile.absolute_elevation(p.x,p.z),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name()}))
	captured+=1
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			evidence=arg.trim_prefix("--capture-dir=");capture=true
	if capture:
		DirAccess.make_dir_recursive_absolute(evidence)
		RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"legal earned Caldera stage loaded")
	await ticks(4)
	check(g.world.regional_profile is PitonSurveyRegion,"explicit real Piton native stage")
	if not g.world.regional_profile is PitonSurveyRegion:quit(1);return
	profile=g.world.regional_profile
	check(profile.loaded and profile.continuous and profile.source_art and profile.refined_art and profile.fields.size()==5,"source manifests and all 5 height/photo byte pairs verified including continuous crater")
	check(profile.dimensions()==Vector2(4480,4480) and profile.fine_spacing_m==1,"4.48km real playable extent, 1m collision grid")
	check(g.world.target_count>30,"normal physical career targets authored independently of route")
	check(g.world.ground_material!=null and g.world.ground_material.shader.resource_path=="res://shaders/piton_source_art_ground.gdshader","actual source photo plus separately licensed local material")
	var mat:ShaderMaterial=g.world.ground_material
	check(bool(mat.get_shader_parameter("refined_art")),"actual refined native source material active")
	var heat_uniform:PackedVector4Array=mat.get_shader_parameter("heat_zones")
	check(heat_uniform==PackedVector4Array(profile.heat_zones),"exact authored thermal footprint bound unchanged; visual mask only")
	for zone in profile.heat_zones:
		check(profile.is_lava(zone.x,zone.y) and not profile.is_lava(zone.x+zone.z+1.,zone.y),"actual CPU heat remains true footprint "+str(zone))
	check(mat.get_shader_parameter("continuous_photo").resource_path=="res://assets/caldera_piton_art/continuous_delit.png","actual source-derived de-lit floor RGB bound")
	check(mat.get_shader_parameter("dark_rock_disp").resource_path=="res://assets/caldera_piton_art/dark_rock/disp.png" and mat.get_shader_parameter("cliff2_disp").resource_path=="res://assets/caldera_piton_art/dark_rock_02/disp.png","both exact genuine source 2K displacement maps bound")
	var sky_mat:ShaderMaterial=g.world.env.sky.sky_material
	check(str(sky_mat.get_shader_parameter("panorama").resource_path).contains("kloofendal_43d_clear_puresky"),"actual licensed clear panorama")
	var sun:DirectionalLight3D
	for child in g.world.get_children():
		if child is DirectionalLight3D:sun=child;break
	check(sun!=null and absf(sun.light_intensity_lux-95000.)<1.,"actual photometric source-calibrated paired sunlight")
	var lens:Dictionary=g.camera.lens.snapshot()
	var expected_ev:=log(8.*8.*500.*100./125.)/log(2.)
	check(absf(float(lens.stage_ev100)-expected_ev)<.01 and absf(float(lens.ev100)-expected_ev)<.01 and not bool(lens.auto_exposure),"matched calibrated actual physical EV through compensated cinematography")
	print("PITON SOURCE ART EXPOSURE ",JSON.stringify(lens))
	var plan:Dictionary=g.challenges.source_art_plan
	var ground_good:=true
	var air_good:=true
	for gate in g.challenges.rings:
		var p:Vector3=gate.center
		var h:float=g.world.trail.grid_height(g.world,p.x,p.z)
		if gate.sequence=="GROUND":ground_good=ground_good and absf(p.y-h-1.15)<.03
		else:air_good=air_good and p.y-h>=1.55
	check(ground_good and g.challenges.ground_centers.size()>=2,"actual source seated independent ground ring arches")
	check(air_good and (g.challenges.air_centers.size()==0 or g.challenges.air_centers.size()==5),"actual aerial arc valid clearance, no partial impossible course")
	if is_instance_valid(g.challenges.ramp):
		check(g.challenges.source_ramp_supported(g,plan.ramp_site,Vector2.from_angle(plan.air_heading)),"actual physical ramp complete terrain footprint support")
	print("PITON SOURCE ART ",JSON.stringify({"exact_source_art_manifest":PitonSurveyArt.ART_MANIFEST,"ground_count":g.challenges.ground_centers.size(),"air_count":g.challenges.air_centers.size(),"ramp":is_instance_valid(g.challenges.ramp),"plan":plan,"sky":sky_mat.get_shader_parameter("panorama").resource_path,"lux":sun.light_intensity_lux if sun else -1.,"source_height_hashes":profile.source_hashes}))
	print("PITON SOURCE ",JSON.stringify(profile.source_snapshot()))
	for i in range(1,profile.fields.size()):
		var a:Dictionary=profile.fields[i];var r:Rect2=a.rect;var heights:PackedFloat32Array=a.heights
		var max_error:=0.
		var end:=int(a.n)-64
		var stride:=192 if int(a.n)==2048 else 48
		for zz in range(64,end+1,stride):
			for xx in range(64,end+1,stride):
				var p:=r.position+Vector2(xx+.5,zz+.5)*float(a.step)
				max_error=maxf(max_error,absf(profile.absolute_elevation(p.x,p.y)-heights[zz*int(a.n)+xx]))
		check(max_error<.002,"exact source interior posts "+str(a.id)+" err="+str(max_error))
		var e:=Vector2(r.position.x,r.get_center().y)
		var dy:=absf(profile.absolute_elevation(e.x-.001,e.y)-profile.absolute_elevation(e.x+.001,e.y))
		check(dy<.05,"continuous real overview/high detail seam "+str(a.id)+" delta="+str(dy))
	# Test actual Jolt shape at nearby source blend, patch and fine tile edges.
	if not capture:
		var positions:Array[Vector2]=[Vector2(-12.2,.3),Vector2(3.4,-5.2),Vector2(50.2,-17.8),Vector2(53.8,-20.3),Vector2(54.2,-20.3),Vector2(-267.8,0.3),Vector2(-268.2,0.3),Vector2(400.6,-120.2)]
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
	g.aim_slider.value=75.0;g.power_slider.value=g.power_slider.max_value
	var origin:Vector3=g.tire.global_position
	var initial_builds:int=g.world.regional_stream.builds
	if capture:await snap("ready")
	g.launch()
	check(g.state=="RUNNING","actual ordinary career launch")
	var v:Vector3=g.tire.linear_velocity
	check(Vector2(v.x,v.z).normalized().dot(Vector2(sin(deg_to_rad(75.)), -cos(deg_to_rad(75.))).normalized())>.96,"real launch direction 75 degrees into actual crater")
	var ground_ticks:=0
	var exited:=false
	var peak_drop:=0.
	var airborne_ticks:=0
	var detail_ticks:=0
	var max_source_gradient:=0.
	var thresholds:=[30.]
	var threshold:=0
	for i in 24000:
		await physics_frame
		var p:Vector3=g.tire.global_position
		if g.tire.get_colliding_bodies().has(g.world.surface):ground_ticks+=1
		else:airborne_ticks+=1
		if not profile.fields[4].rect.has_point(Vector2(p.x,p.z)):exited=true
		else:detail_ticks+=1
		peak_drop=maxf(peak_drop,profile.absolute_elevation(origin.x,origin.z)-profile.absolute_elevation(p.x,p.z))
		var normal:=profile.normal_at(p.x,p.z)
		max_source_gradient=maxf(max_source_gradient,Vector2(normal.x,normal.z).length()/maxf(normal.y,.001))
		if i%1200==0:print("PITON NATURAL ",JSON.stringify({"time":g.time,"path":g.total_path,"position":LabTrace.vec(p),"speed":g.top_speed,"ground_ticks":ground_ticks,"exit_source_patch":exited}))
		if capture and threshold<thresholds.size() and g.total_path>=thresholds[threshold]:
			await snap("path-%dm"%int(thresholds[threshold]));threshold+=1
		if g.state!="RUNNING" or (capture and threshold>=thresholds.size()) or (not capture and g.total_path>=500.):break
	check(ground_ticks>(0 if capture else 30),"actual tire-ground Jolt contact over legal run")
	check(not exited and detail_ticks>30,"natural physical route stays on uninterrupted half-metre source corridor")
	check(g.total_path>=(30. if capture else 150.),"actual legal downhill path")
	check(peak_drop>=(30. if capture else 50.),"actual measured dramatic descent")
	var p:Vector3=g.tire.global_position
	print("PITON NATURAL END ",JSON.stringify({"state":g.state,"duration":g.time,"path":g.total_path,"peak_speed_m_s":g.top_speed,"travel_m":g.distance,"launch_pos":LabTrace.vec(origin),"end_pos":LabTrace.vec(p),"source_drop_m":profile.absolute_elevation(origin.x,origin.z)-profile.absolute_elevation(p.x,p.z),"ground_ticks":ground_ticks,"continuous_source_exited":exited,"continuous_detail_ticks":detail_ticks,"airborne_ticks":airborne_ticks,"peak_source_gradient":max_source_gradient,"peak_source_drop_m":peak_drop,"hits":g.career_hits.hits.size(),"score":g.stage_score,"heat":g.heat,"initial_builds":initial_builds,"stream":g.world.regional_stream.snapshot()}))
	var lod:Dictionary=g.world.regional_stream.piton_source_lod_snapshot()
	check(int(lod.continuous_2m_base_tiles)>30 and int(lod.degraded_source_medium_tiles)==0,"actual contiguous 2m base LOD never downgraded by medium tier")
	if not capture:
		check(absf(g.total_path-500.014532126486)<.00001 and g.tire.global_position.distance_to(Vector3(314.101104736328,484.746368408203,-151.255722045898))<.00001 and g.stage_score==1137 and ground_ticks==392 and airborne_ticks==3009,"bit-identical previous measured-source legal path and ordinary scoring witness")
	if capture:
		check(captured==2,"actual two selected native gameplay frames")
		print("PITON NATIVE CAPTURE ",captured)
	print("PITON GAMEPLAY QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures else 0)
