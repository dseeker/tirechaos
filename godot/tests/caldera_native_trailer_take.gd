extends SceneTree
# Native continuous actual legal Caldera career run; only record after real
# lava contact. Camera-only manual HERO at the live tire, clean HUD.
var output:=""
var source_sha:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);await ticks(4)
	for i in 3:g.career.progress.clean_stars[i]=2
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(3);return
	await ticks(4)
	g._select_tire(5);g.slow_enabled=false
	var w:MountainWorld=g.world
	var fx:CalderaVFX=w.caldera_vfx
	var site:=w.targets.get_node_or_null("B3-EXP-00-02") as DescentTarget
	if site==null or not is_instance_valid(fx) or not is_instance_valid(w.caldera_lava_geometry):quit(4);return
	var aim:=Vector2(site.position.x,site.position.z)-CalderaRadialRegion.START_RIM
	var angle:=fposmod(rad_to_deg(aim.angle())+90.,360.)
	g.aim_slider.value=angle
	g.power_slider.value=g.power_slider.max_value
	var power:=float(g.power_slider.value)
	g.launch()
	var first_heat:=0.0
	for i in 24000:
		await physics_frame
		if g.state!="RUNNING":printerr("Actual run ended before lava take");quit(5);return
		var p:Vector3=g.tire.global_position
		if w.surface_kind(p.x,p.z)=="LAVA" and g.heat>0.0 and g.tire.linear_velocity.length()>0.05:
			first_heat=g.heat;break
	if first_heat<=0.0:quit(6);return
	var cam:DescentCamera=g.camera
	for i in 8:
		if cam.manual==DescentCamera.Shot.HERO:break
		cam.cycle()
	cam.initialized=false
	cam.update_camera(1.0/30.0,g.tire.global_position,g.tire.linear_velocity,true,w)
	for layer in root.find_children("*","CanvasLayer",true,false):
		if layer is CanvasLayer and not layer is CinematicLensFX:layer.visible=false
	var geo:CalderaLavaGeometry=w.caldera_lava_geometry
	geo.drain_pending()
	var start_splashes:=fx.contact_splashes
	var start_smoke:=fx.smoke_emitted
	var start_path:=float(g.total_path)
	var rows:Array[Dictionary]=[]
	RenderingServer.render_loop_enabled=true
	for i in 120:
		await process_frame
		await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		if im==null or im.get_size()!=Vector2i(1280,720):quit(7);return
		var file:=output.path_join("frame_%04d.png"%i)
		if im.save_png(file)!=OK:quit(8);return
		var p:Vector3=g.tire.global_position
		var row:Dictionary={"frame":i,"simulation_s":g.time,"state":g.state,"position":LabTrace.vec(p),"velocity":LabTrace.vec(g.tire.linear_velocity),"speed":g.tire.linear_velocity.length(),"path":g.total_path,"score":g.stage_score,"heat":g.heat,"surface":w.surface_kind(p.x,p.z),"smoke_emitted":fx.smoke_emitted,"contact_splashes":fx.contact_splashes,"char_damage":fx.char_damage,"active_particles":fx.particles.size(),"bubbles":geo.bubble_node.multimesh.visible_instance_count,"vapor":geo.vapor_node.multimesh.visible_instance_count,"camera":LabTrace.vec(cam.global_position),"lens_mm":cam.lens.focal_mm,"camera_shot":cam.shot,"framed":cam.is_position_in_frustum(p),"sha256":FileAccess.get_sha256(file)}
		rows.append(row)
		if i%10==0:print("ACTUAL LAVA TRAILER ",JSON.stringify(row))
		if g.state!="RUNNING":printerr("Actual run ended during continuous take");quit(9);return
	var file:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"source_sha":source_sha,"take":"caldera-lava","normal_legal_gameplay":true,"camera_operator_only":true,"fps":30,"physics_hz":120,"aim_deg":angle,"launch_power":power,"first_heat":first_heat,"start_path":start_path,"start_splashes":start_splashes,"start_smoke":start_smoke,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"rows":rows}, "  "))
	quit(0)
