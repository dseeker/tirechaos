extends SceneTree
## Actual same-world needle/crown shader comparison, only forest materials
## change. Exact same terrain stream and actual camera geography as previous
## whole-strata matched art 01/07/08 inspection.
var g:Node3D
var cam:Camera3D
var output:String
var saved:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func snap(name:String,eye:Vector3,look:Vector3,fov:float)->void:
	cam.global_position=eye;cam.look_at(look);cam.fov=fov
	var h:=g.world.regional_upland_landscape as DolomiteSurveyHabitat
	var f:=h.dense_forest
	f.sync_view(eye,g.tire.global_position,true)
	var before:=f.field_digest
	for refined in [false,true]:
		f.set_refined_light(refined)
		RenderingServer.render_loop_enabled=true
		for i in 3:await process_frame;await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		var status:=image.save_png(output.path_join(name+("-after" if refined else "-before")+".png"))
		saved+=int(status==OK);bad+=int(status!=OK or f.field_digest!=before)
		print("SCHLERN NEEDLE LIGHT FRAME ",name," refined=",refined," save=",status," eye=",eye," look=",look," FOV=",fov," stream=",JSON.stringify(f.snapshot()))
		RenderingServer.render_loop_enabled=false
func inspect(p:DolomiteSurveyTerrain,q:Vector2,l:Vector2,height:float,name:String)->void:
	var eye:=Vector3(q.x,p.height(q.x,q.y)+height,q.y)
	var look:=Vector3(l.x,p.height(l.x,l.y)+.4,l.y)
	g.world.sync_region(eye,Vector3.ZERO)
	g.world.regional_upland_landscape.sync(eye,Vector3.ZERO,true)
	await snap(name,eye,look,63.0)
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
	var h:=g.world.regional_upland_landscape as DolomiteSurveyHabitat
	if p==null or h==null or h.dense_forest==null:quit(4);return
	cam=g.camera;g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current();hide_canvas(root)
	# Real source near/far crown material changes only, not global lighting.
	var eye:=Vector3(3039.0,p.height(3039,-3422)+5.0,-3422.0)
	await snap("01-seiser-alm-approx-external",eye,Vector3(-110,1340,-720),20.0)
	await inspect(p,Vector2(1300,-950),Vector2(1328,-924),4.5,"07-east-valley-no-patch")
	await inspect(p,Vector2(-1800,850),Vector2(-1776,865),5.0,"08-southwest-no-patch")
	print("SCHLERN NEEDLE LIGHT NATIVE ",saved,"/6 errors=",bad)
	g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw
	quit(int(saved!=6 or bad>0))
