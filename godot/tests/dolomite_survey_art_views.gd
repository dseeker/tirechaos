extends SceneTree
## Matched actual native survey terrain views with/without optional art.
## Camera inspection only, never moves tire or changes gameplay result.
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
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();print("SCHLERN ART NATIVE ",name," save=",image.save_png(output.path_join(name+".png"))," renderer=",RenderingServer.get_current_rendering_method()," eye=",LabTrace.vec(eye)," look=",LabTrace.vec(look)," fov=",fov)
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
	cam=g.camera;g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	var tire:Vector3=g.tire.global_position
	await snap("01-ready-ui",cam.global_position,cam.global_position-cam.global_basis.z*10.0,cam.fov)
	hide_canvas(root)
	var eye:=tire+Vector3(-26,22,12);eye.y=maxf(eye.y,p.height(eye.x,eye.z)+12.0)
	var look:=tire+Vector3(180,0,45);look.y=p.height(look.x,look.z)+5.0
	await snap("02-summit-wide",eye,look,65.0)
	var nd:=maxf(2.4,float(g.effective_spec().radius)*3.1)
	eye=tire+Vector3(-nd*.72,nd*.42,nd*.75);eye.y=maxf(eye.y,p.height(eye.x,eye.z)+.68)
	await snap("03-summit-close",eye,tire+Vector3(nd*.36,0,0),63.0)
	# Four actual fixed geography inspections of different sectors/depths.
	# Camera and terrain support populated from exact surveyed height field.
	for row in [[1,650.0,"04-northeast-plateau",14.0],[2,1400.0,"05-east-escarpment",20.0],[6,2000.0,"06-west-grove",10.0],[4,1750.0,"07-south-grove",10.0]]:
		var a:float=TAU*int(row[0])/8.0;var center:=p.radial_site(a,float(row[1]));var axis:=Vector2(sin(a),-cos(a));var side:=Vector2(-axis.y,axis.x)
		var e:=center-axis*12.0+side*9.0;var l:=center+axis*65.0
		eye=Vector3(e.x,p.height(e.x,e.y)+float(row[3]),e.y);look=Vector3(l.x,p.height(l.x,l.y)+4.0,l.y)
		g.world.sync_region(eye,Vector3.ZERO)
		if is_instance_valid(g.world.regional_upland_landscape):g.world.regional_upland_landscape.sync(eye,Vector3.ZERO,true)
		await snap(str(row[2]),eye,look,64.0)
	g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw;quit()
