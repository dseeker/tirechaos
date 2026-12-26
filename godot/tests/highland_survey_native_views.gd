extends SceneTree
# Genuine native survey stage views, no tire or target spoofing.
var g:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func snap(name:String,eye:Vector3,look:Vector3,fov:float)->void:
	g.camera.global_position=eye;g.camera.look_at(look);g.camera.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	print("HIGHLAND SURVEY NATIVE ",name," save=",root.get_texture().get_image().save_png(output.path_join(name+".png"))," eye=",eye," look=",look," FOV=",fov," renderer=",RenderingServer.get_current_rendering_method())
	RenderingServer.render_loop_enabled=false
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	g.career.progress.clean_stars[0]=2;g.career.progress.clean_scores[0]=1265
	if not g._career_set_stage(1,CareerProgress.Mode.CAREER):quit(3);return
	for i in 4:await physics_frame
	var w:MountainWorld=g.world;var p:RegionalTerrainScale=w.regional_profile
	if p==null or not p.has_method("highland_survey_snapshot"):quit(4);return
	g.set_process(false);g.set_physics_process(false);g.camera.set_process(false);g.camera.set_physics_process(false)
	var tire:Vector3=g.tire.global_position
	await snap("01-actual-ready-ui",g.camera.global_position,g.camera.global_position-g.camera.global_basis.z*10.,g.camera.fov)
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	await snap("02-actual-north-west-summit",tire+Vector3(-8,24,12),Vector3(-225,p.height(-225,-720)+5.,-720),62.)
	for row in [[0,850.,"03-actual-north-valley",14.],[2,650.,"04-actual-east-cliff",24.],[7,1050.,"05-actual-northwest-glen",24.]]:
		var a:float=TAU*int(row[0])/8.;var q:Vector2=p.call("radial_site",a,float(row[1]));var l:Vector2=p.call("radial_site",a,float(row[1])+95.)
		var eye:=Vector3(q.x,p.height(q.x,q.y)+float(row[3]),q.y);var look:=Vector3(l.x,p.height(l.x,l.y)+5.,l.y)
		w.sync_region(eye,Vector3.ZERO);await physics_frame
		await snap(row[2],eye,look,64.)
	quit()
