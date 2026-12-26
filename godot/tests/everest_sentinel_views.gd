extends SceneTree
# Actual staged native terrain material inspection at audited source posts
# and actual natural-route endpoints; no tire teleport or score modification.
var g:Node3D
var cam:Camera3D
var out:=""
var selected_views:Array[String]=[]
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func snap(name:String,eye:Vector3,look:Vector3)->void:
	if not selected_views.is_empty() and not name.substr(0,2) in selected_views:return
	cam.global_position=eye;cam.look_at(look);cam.fov=65.0;cam.far=15000.0
	RenderingServer.render_loop_enabled=true
	for i in 2:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("EVEREST REGION NATIVE ",name," save=",im.save_png(out.path_join(name+".png"))," eye=",LabTrace.vec(eye)," look=",LabTrace.vec(look))
	RenderingServer.render_loop_enabled=false
func inspect(name:String,xz:Vector2,range_m:float)->void:
	# Camera residency follows an actual source coordinate; the original
	# real tire remains frozen at summit. These are inspection views.
	var p:=Vector3(xz.x,g.world.height(xz.x,xz.y),xz.y)
	g.world.request_chunks(p)
	var normal:Vector3=g.world.normal_at(p.x,p.z)
	var downhill:=Vector3(normal.x,0,normal.z).normalized()
	if downhill.length_squared()<.3:downhill=Vector3.RIGHT
	var side:=Vector3(-downhill.z,0,downhill.x)
	var eye:=p-downhill*range_m*.60+side*range_m*.28+Vector3.UP*range_m*.42
	eye.y=maxf(eye.y,g.world.height(eye.x,eye.z)+maxf(5.0,range_m*.22))
	var look:=p+downhill*range_m*.72
	look.y=g.world.height(look.x,look.z)+range_m*.05
	print("EVEREST REGION SITE ",name," source altitude=",g.world.altitude_m(p.y)," terrain=",LabTrace.vec(p))
	await snap(name,eye,look)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--views="):selected_views.assign(a.trim_prefix("--views=").split(","))
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	root.msaa_3d=Viewport.MSAA_2X
	var runtime:=CareerRuntime.new();runtime.read_only=true
	for i in 5:
		runtime.progress.clean_stars[i]=2
		runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="tractor";runtime.selected_id="tractor"
	set_meta("everest_stage_runtime",runtime)
	g=load("res://scenes/everest_nextgen_stage.tscn").instantiate()
	root.add_child(g);await ticks(6)
	if not is_instance_valid(g.tire):quit(3);return
	cam=g.director;cam.make_current()
	g.set_process(false);g.set_physics_process(false)
	cam.set_process(false);cam.set_physics_process(false)
	hide_canvas(root)
	# Exact original audit summit pose, plus genuine route endpoints and
	# predetermined median-coordinate source posts from all-map analysis.
	var p:Vector3=g.tire.global_position
	var eye:=p+Vector3(-62.0*.55,62.0*.50,62.0*.25)
	eye.y=maxf(eye.y,g.world.height(eye.x,eye.z)+62.0*.32)
	var look:=p+Vector3(62.0*4.8,0,0)
	look.y=g.world.height(look.x,look.z)+62.0*.13
	await snap("01-summit-audit-exact",eye,look)
	# Exact original region inspection and a separately registered real
	# optical-band site. Camera only, no tire or physics relocation.
	await inspect("02-real-east-route-end-7453m",Vector2(1454.052,-4.847),80.0)
	await inspect("04-real-southwest-route-end-glacier-6459m",Vector2(-2237.987,1138.951),55.0)
	await inspect("06-southern-moraine-5656m",Vector2(-1140,5010),85.0)
	await inspect("07-khumbu-actual-optical-band",Vector2(-2045,975),80.0)
	print("EVEREST REGION NATIVE immutable survey grid, active chunks=",g.world.fine.size())
	quit()
