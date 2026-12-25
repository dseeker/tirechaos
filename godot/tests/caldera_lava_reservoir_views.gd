extends SceneTree
# Actual same-world reservoir material comparison, only the bounded true
# free surface toggled. No physical changes, no camera path claim.
var g:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(label:String,at:Vector3,target:Vector3,enabled:bool,t:=8.)->void:
	var geo:CalderaLavaGeometry=g.world.caldera_lava_geometry;geo.visible=true
	geo.reservoir.visible=enabled;geo.clock=t;geo.material.set_shader_parameter("lava_clock",t);geo.reservoir.step(t)
	g.world.ground_material.set_shader_parameter("wind_clock",t)
	g.camera.global_position=at;g.camera.look_at(target);g.camera.fov=65.
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var rc:=root.get_texture().get_image().save_png(output.path_join(label+".png"))
	print("RESERVOIR_NATIVE ",label," save=",rc," eye=",at," focus=",target," level=",geo.reservoir.level," visible=",enabled," clock=",t)
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 3:g.career.progress.clean_stars[i]=2
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(3);return
	await ticks(3);g._select_tire(5);g.set_process(false);g.set_physics_process(false)
	g.camera.set_process(false);g.camera.set_physics_process(false);g.camera.make_current()
	for c in g.find_children("*","CanvasLayer",true,false):c.visible=false
	var w:MountainWorld=g.world;var geo:CalderaLavaGeometry=w.caldera_lava_geometry
	if not is_instance_valid(geo) or not is_instance_valid(geo.reservoir) or not geo.reservoir.valid:quit(3);return
	var r:=geo.reservoir;var p:=Vector2(CalderaLavaReservoir.SEED)
	var focus:=Vector3(p.x,r.level,p.y)
	w.sync_region(focus);geo.drain_pending()
	var spec:Dictionary=g.effective_spec();geo.set_subject(g.tire.global_position,float(spec.radius),float(spec.width));await ticks(2)
	var poses:Dictionary={"overhead":Vector3(37.8,r.level+6.,1.5),"grazing":Vector3(39.8,r.level+1.15,3.8),"opposite":Vector3(33.2,r.level+1.65,7.8),"wide":Vector3(48.,r.level+12.,-8.)}
	for label in poses:
		var eye:Vector3=poses[label];eye.y=maxf(eye.y,w.surface_fx_height(eye.x,eye.z)+.75)
		await snap(label+"-before",eye,focus,false)
		await snap(label+"-after",eye,focus,true)
		if label=="grazing":await snap(label+"-after-motion",eye,focus,true,14.)
	print("RESERVOIR_NATIVE_ACTUAL ",JSON.stringify({"level":r.level,"area":r.area_m2,"volume":r.volume_m3,"triangles":r.triangle_count,"mesh":r.surface_mesh.mesh.get_surface_count(),"collision_descendants":r.find_children("*","CollisionObject3D",true,false).size()}))
	quit()
