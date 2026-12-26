extends SceneTree
# Actual same-pose art-only A/B. The player body is never repositioned.
# Camera/terrain art reference selects existing representative profile seats.
const Progress=preload("res://scripts/career_progress.gd")
var g:Node3D
var out:=""
func _initialize()->void:call_deferred("run")
func snap(label:String,at:Vector3,target:Vector3,fov:float)->void:
	var art:CalderaBiomeScatter=g.world.caldera_biome_scatter
	var tree_visuals:Array[Node]=g.world.find_children("CalderaScorchedTrunks*","MultiMeshInstance3D",true,false)
	for enabled in [false,true]:
		art.visible=enabled
		for tree:MultiMeshInstance3D in tree_visuals:tree.visible=enabled
		g.camera.global_position=at;g.camera.look_at(target);g.camera.fov=fov
		RenderingServer.render_loop_enabled=true
		for i in 3:await RenderingServer.frame_post_draw
		var p:=out.path_join(label+("-after" if enabled else "-before")+".png")
		print("BIOME CAPTURE file=",p," renderer=",RenderingServer.get_current_rendering_method()," result=",root.get_texture().get_image().save_png(p)," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," cells=",art.live.size()," instances=",art.active_count)
		RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 6:g.career.progress.clean_stars[i]=3
	g.career.progress.clean_scores.assign([1600,2200,3200,3800,4200,5000])
	if not g._career_set_stage(3,Progress.Mode.CAREER):quit(2);return
	await physics_frame
	var world:MountainWorld=g.world
	var art:=world.caldera_biome_scatter
	var terrain:=world.regional_profile as CalderaRadialRegion
	if art==null:quit(3);return
	g.set_process(false);g.set_physics_process(false)
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	var q:=terrain.route_point(700.0,2,22.0)
	var pos:=Vector3(q.x,terrain.collision_height(q.x,q.y),q.y)
	world.sync_region(pos)
	for i in 35:
		art.sync_at(pos)
		if art.pending<=0:break
	# Pick a real largest clast in a populated patch, then same actual camera.
	var best:Dictionary={}
	for k in art.records:
		for r:Dictionary in art.records[k]:
			if r.ground.distance_to(pos)>24.0:continue
			if best.is_empty() or r.size>best.size:best=r
	if best.is_empty():quit(4);return
	var p:Vector3=best.ground
	var radial:Vector3=Vector3(p.x-CalderaRadialRegion.CRATER.x,0,p.z-CalderaRadialRegion.CRATER.y).normalized()
	var at:=p+radial*8.0+Vector3.UP*2.7
	at.y=maxf(at.y,terrain.collision_height(at.x,at.z)+2.0)
	await snap("01-actual-ash-pocket",at,p+Vector3.UP*.15,57.0)
	# Lower cold-margin real wood patch, same camera pose for both states.
	if not art.trees.is_empty():
		var tr:Transform3D=art.trees[0]
		var t:=tr.origin
		world.sync_region(t)
		for i in 35:
			art.sync_at(t)
			if art.pending<=0:break
		var side:=Vector3(1,0,1).normalized()
		var eye:=t+side*14.0+Vector3.UP*3.0
		eye.y=maxf(eye.y,terrain.collision_height(eye.x,eye.z)+2.0)
		await snap("02-actual-charred-margin",eye,t+Vector3.UP*1.6,58.0)
	quit()
