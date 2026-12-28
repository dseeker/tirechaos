extends SceneTree
# Natural Swiss launch, then isolated local release conditions on the exact
# same authored stage collision. No contact flags or synthetic impulses.
var g:Node3D
var checks:=0
var failures:=0
var path:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->void:
	if path.is_empty() or DisplayServer.get_name()=="headless":return
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	check(im.save_png(path.path_join(name+".png"))==OK,"actual native "+name)
	RenderingServer.render_loop_enabled=false
func local_release(x:float,z:float,height:float,vel:Vector3,spin:float)->SnowContactFX:
	if g.state=="RUNNING":g._finish("QA RESET")
	g.prepare()
	await ticks(3)
	g.launch()
	await ticks(1)
	var fx:SnowContactFX=g.world.trail.snow_fx
	fx.reset_contact()
	g.tire.position=Vector3(x,g.world._lake_ground_height(x,z)+height,z)
	g.tire.rotation=Vector3.ZERO
	g.tire.linear_velocity=vel
	g.tire.angular_velocity=Vector3(0,0,spin)
	g.camera.initialized=false
	return fx
func report_contact(name:String,fx:SnowContactFX)->void:
	print("MATCHED CONTACT ",name," ",JSON.stringify({"snapshot":fx.snapshot(),"position":LabTrace.vec(g.tire.position),"linear":LabTrace.vec(g.tire.linear_velocity),"angular":LabTrace.vec(g.tire.angular_velocity),"score":g.stage_score}))
	print("PHOTO CONTACT ",name," ",JSON.stringify(fx.photographic_snapshot()))
func run()->void:
	var maximum:=0.0
	var profile:=[]
	for j in 13:
		var u:=float(j)/12.0
		var h:=SnowContactFX.photographic_profile(u,.20,.8).x
		profile.append(h)
		maximum=maxf(maximum,h)
	check(profile[0]==0.0 and profile[6]==0.0 and profile[12]==0.0 and maximum>.16,"optical groove-floor and symmetric raised profile; no depression of collider")
	for j in 13:check(is_equal_approx(profile[j],profile[12-j]),"symmetric berm source %d"%j)
	print("PROFILE ",JSON.stringify(profile))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):path=a.trim_prefix("--capture-dir=")
	if not path.is_empty():DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent.tscn").instantiate()
	root.add_child(g)
	g.practice_mode=true
	await ticks(4)
	check(g.biome==4,"actual Swiss authored stage")
	if g.biome!=4:quit(1);return
	g.slow_enabled=false
	g._select_tire(1)
	g.power_slider.value=14
	g.aim_slider.value=16
	g.launch()
	await ticks(5)
	var fx:SnowContactFX=g.world.trail.snow_fx
	check(is_instance_valid(fx),"shared snow effect automatically wired")
	if not is_instance_valid(fx):quit(1);return
	for i in 600:
		await physics_frame
		if g.state!="RUNNING":break
		if fx.rut_count>=12 and fx.emitted_powder>=35:break
	report_contact("natural",fx)
	var natural:=fx.snapshot()
	print("SNOW NATURAL SWISS ",JSON.stringify(natural))
	check(fx.powder_samples>5 and fx.emitted_powder>20 and fx.rut_count>4,"natural skier-style rolling contact emits sustained powder and trail")
	check(fx.peak_pressure>0.0 and fx.peak_slip>=0.0,"actual solver pressure and slip observed")
	if not path.is_empty() and fx.visuals:
		# Same actual simulated frame, one visibility change only. No
		# fabricated score, contact, particle placement or edited imagery.
		paused=true
		var point:Vector3=g.tire.position
		var heading:Vector3=g.tire.linear_velocity.normalized()
		if heading.length_squared()<.2:heading=Vector3.RIGHT
		g.camera.position=point-heading*3.4+Vector3.UP*2.15+Vector3(0,0,2.4)
		g.camera.look_at(point-heading*.65)
		g.camera.fov=52
		fx.visible=false
		await snap("01-natural-swiss-powder-hidden")
		fx.visible=true
		await snap("02-natural-swiss-powder-visible")
		paused=false
	var before:=fx.snapshot()
	fx=await local_release(12,9,3.8,Vector3(22,-12,4),2)
	await ticks(15)
	report_contact("air",fx)
	var air:=fx.snapshot()
	check(air.powder_contacts==before.powder_contacts or air.powder_contacts<=before.powder_contacts+2,"initial airborne interval adds no continuous powder")
	for i in 160:
		await physics_frame
		if fx.burst_count>int(before.landing_bursts) and fx.emitted_powder>int(before.powder_emitted)+15:break
	report_contact("landing",fx)
	var impact:=fx.snapshot()
	print("SNOW LOCAL LANDING ",JSON.stringify(impact))
	check(impact.landing_bursts>before.landing_bursts,"actual high-speed touchdown triggers additional burst")
	check(impact.max_visual_depth_m>=before.max_visual_depth_m or fx.peak_depth>=before.max_visual_depth_m,"landing compaction reaches rolling depth")
	check(impact.peak_slip_mps>2.0,"actual skid tangential contact velocity")
	check(impact.rut_count>=before.rut_count and impact.powder_emitted>before.powder_emitted,"persistent track accumulates after second launch")
	if not path.is_empty() and fx.visuals:
		await ticks(14) # real powder blossoms after the first actual landing
		paused=true
		var point:Vector3=g.tire.position
		g.camera.position=point+Vector3(-3.3,1.8,3.3)
		g.camera.look_at(point-Vector3(g.tire.linear_velocity).normalized()*.9)
		g.camera.fov=50
		await snap("03-staged-real-skid-landing")
		paused=false
	fx=await local_release(9,0,1.1,Vector3(10,-1,0),-8)
	var ice_before:=fx.snapshot()
	for i in 60:
		await physics_frame
		if fx.ice_samples>=int(ice_before.ice_contacts)+6:break
	report_contact("ice",fx)
	var ice:=fx.snapshot()
	print("SNOW LOCAL ICE ",JSON.stringify(ice))
	check(ice.ice_contacts>ice_before.ice_contacts,"real hard-ice contact independently classified")
	check(ice.powder_emitted==ice_before.powder_emitted,"hard ice does not emit loose powder")
	fx=await local_release(120,12,1.0,Vector3(8,-1,0),-8)
	var grass:=fx.snapshot()
	await ticks(60)
	report_contact("grass",fx)
	check(fx.powder_samples==grass.powder_contacts and fx.ice_samples==grass.ice_contacts,"actual grass contact emits no snow")
	check(fx.kind_at(Vector3(39,g.world.height(39,0),0))=="WATER","water remains distinct, never snow")
	check(fx.kind_at(Vector3(120,g.world.height(120,12),12))=="GRASS","snowline obeys original surface classification")
	check(fx.rut_count>=before.rut_count,"persistent run-local visual stamps retained")
	if fx.visuals:
		check(fx.powder_instances.multimesh.instance_count<=320 and fx.flake_instances.multimesh.instance_count<=72,"strict two instanced particle pool budgets")
		check(fx.marks.size()<=32,"strict bounded local ribbon batches")
		check(fx.peak_particles<=392,"particles remain bounded")
	print("SNOW CONTACT QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
