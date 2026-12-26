extends SceneTree
# Diagnostic only: one actual stage allocation and identical survey terrain;
# the new density render layer is toggled, original sparse tree range restored.
var g:Node3D
var cam:Camera3D
var output:String
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func snap(name:String,eye:Vector3,look:Vector3)->void:
	cam.global_position=eye;cam.look_at(look);cam.fov=64.
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();print("SCHLERN FOREST FRAME ",name," save=",image.save_png(output.path_join(name+".png"))," eye=",eye," look=",look)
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
	var h:=g.world.regional_upland_landscape as DolomiteSurveyHabitat
	if p==null or h==null or h.dense_forest==null:quit(4);return
	var f:=h.dense_forest
	cam=g.camera;g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current();hide_canvas(root)
	var poses:Array=[]
	var tire:Vector3=g.tire.global_position
	var q:=p.radial_site(TAU*7./8.,1700.)
	poses.append(["01-summit",tire+Vector3(-8,18,8),Vector3(q.x,p.height(q.x,q.y)+8.,q.y)])
	for row in [[7,1250.,"02-northwest-belt",90.,550.],[6,2000.,"03-west-grove",14.,95.]]:
		var a:float=TAU*int(row[0])/8.;var center:=p.radial_site(a,float(row[1]));var axis:=Vector2(sin(a),-cos(a));var side:=Vector2(-axis.y,axis.x)
		var e:=center-axis*12.+side*9.;var l:=center+axis*float(row[4])
		poses.append([row[2],Vector3(e.x,p.height(e.x,e.y)+float(row[3]),e.y),Vector3(l.x,p.height(l.x,l.y)+5.,l.y)])
	var close:=p.radial_site(TAU*6./8.,2000.)
	var ids:=f._query(close-Vector2.ONE*160.,close+Vector2.ONE*160.)
	for id in ids:
		var rec:=f.record(id)
		if not rec.inside or rec.canopy<.65:continue
		var loc:Vector3=rec.pos;var eye:=loc+Vector3(10,4,9);eye.y=maxf(eye.y,p.height(eye.x,eye.z)+3.)
		poses.append(["04-close-source-forest",eye,loc+Vector3(0,5,0)]);break
	for row in poses:
		var eye:Vector3=row[1];var look:Vector3=row[2]
		g.world.sync_region(eye,Vector3.ZERO);h.sync(eye,Vector3.ZERO,true);f.sync_view(eye,eye,true);await ticks(2)
		f.visible=false
		for group in h.batches.values():
			if h.models[group.sku].tree:group.node.visibility_range_end=1100.0 if f.low else 1800.0
		await snap(str(row[0])+"-before",eye,look)
		f.visible=true
		for group in h.batches.values():
			if h.models[group.sku].tree:group.node.visibility_range_end=360.0 if f.low else 600.0
		await snap(str(row[0])+"-after",eye,look)
		print("SCHLERN FOREST REAL STREAM ",JSON.stringify(f.snapshot()))
	g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw;quit()
