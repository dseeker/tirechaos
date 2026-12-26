extends SceneTree
## Actual game geometry camera inspection, matched A/B before and after the
## measured cliff LOD pilot. Reference photograph is not georegistered;
## Seiser Alm external pose is an independent nearby surveyed viewpoint.
var g:Node3D
var cam:Camera3D
var output:String
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func snap(name:String,eye:Vector3,look:Vector3,fov:float)->void:
	cam.global_position=eye;cam.look_at(look);cam.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();print("SCHLERN CLIFF NATIVE ",name," save=",image.save_png(output.path_join(name+".png"))," renderer=",RenderingServer.get_current_rendering_method()," eye=",LabTrace.vec(eye)," look=",LabTrace.vec(look)," fov=",fov)
	RenderingServer.render_loop_enabled=false
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(3);return
	await ticks(5)
	var p:=g.world.regional_profile as DolomiteSurveyTerrain
	if p==null:quit(4);return
	cam=g.camera;g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current();hide_canvas(root)
	# Nearby documented Seiser Alm camera geography, but not a claim of exact
	# photo pose. Original reference uses 79mm equivalent, here vertical20deg.
	var eye:=Vector3(3039.0,p.height(3039,-3422)+5.0,-3422.0)
	await snap("01-seiser-alm-approx-external",eye,Vector3(-110,1340,-720),20.0)
	if "--only-external" in OS.get_cmdline_user_args():
		print("SCHLERN CLIFF STREAM ",JSON.stringify(g.world.regional_stream.snapshot()))
		g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw;quit();return
	eye=Vector3(3400,p.height(3400,-1100)+8.0,-1100)
	await snap("02-east-external-massif",eye,Vector3(-300,1300,-650),34.0)
	eye=Vector3(1000,p.height(1000,-1900)+40.0,-1900)
	g.world.sync_region(eye,Vector3.ZERO)
	if is_instance_valid(g.world.regional_upland_landscape):g.world.regional_upland_landscape.sync(eye,Vector3.ZERO,true)
	await snap("03-northeast-escarpment",eye,Vector3(-327,1250,-1480),43.0)
	var q:=Vector2(1275.7367,-949.5968);eye=Vector3(q.x,p.height(q.x,q.y)+3.0,q.y)
	var l:=q+Vector2(-58,-42);var look:=Vector3(l.x,p.height(l.x,l.y)+5.0,l.y)
	g.world.sync_region(eye,Vector3.ZERO)
	if is_instance_valid(g.world.regional_upland_landscape):g.world.regional_upland_landscape.sync(eye,Vector3.ZERO,true)
	await snap("04-georegistered-dense-forest-coverage",eye,look,65.0)
	var tire:Vector3=g.tire.global_position;eye=tire+Vector3(-7,5,-4);eye.y=maxf(eye.y,p.height(eye.x,eye.z)+2.0)
	look=Vector3(1700,p.height(1700,1800)+4.0,1800)
	g.world.sync_region(eye,Vector3.ZERO)
	if is_instance_valid(g.world.regional_upland_landscape):g.world.regional_upland_landscape.sync(eye,Vector3.ZERO,true)
	await snap("05-summit-rosengarten-direction",eye,look,65.0)
	print("SCHLERN CLIFF STREAM ",JSON.stringify(g.world.regional_stream.snapshot()))
	g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw;quit()
