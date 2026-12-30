extends SceneTree
# Tiny actual native camera raster transport witness. Synthetic color
# geometry only: no game scene, physics/art or runtime setting claim.
var drawn:int=0
var checks:int=0
var failures:int=0
var out:String=""
var rows:Array[Dictionary]=[]
var flush_receipts:Array[Dictionary]=[]
var camera:Camera3D
var red:MeshInstance3D
var blue:MeshInstance3D
const RED_POS:=Vector3(-2.,.65,0.)
const BLUE_POS:=Vector3(2.,.65,0.)
func _initialize()->void:call_deferred("run")
func on_draw()->void:drawn+=1
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func quality()->bool:
	return root.use_taa and root.msaa_3d==Viewport.MSAA_2X and is_equal_approx(root.scaling_3d_scale,1.) and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan"
func marker(p:Vector3,c:Color)->MeshInstance3D:
	var node:=MeshInstance3D.new();var cube:=BoxMesh.new();cube.size=Vector3(1.3,1.3,1.3);node.mesh=cube
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=c;node.material_override=mat
	root.add_child(node);node.global_position=p;return node
func pose(target:Vector3,distance:float,fov:float)->void:
	camera.global_position=target+Vector3(0,0,distance)
	camera.look_at(target,Vector3.UP)
	camera.fov=fov
func draw()->void:
	var before:int=drawn
	check(quality() and not RenderingServer.render_loop_enabled,"actual native quality before force_draw")
	RenderingServer.force_draw(true,1.0/60.);RenderingServer.force_sync()
	if drawn==before:await process_frame
	check(drawn==before+1 and quality(),"one actual frame_post_draw with quality unchanged")
func snapshot(label:String,intended:Vector3,process_start:int,flush:bool,reset_history:bool)->void:
	var pre_draw:int=drawn
	if reset_history:
		while drawn%16!=0 and failures==0:await draw()
		var aligned:int=drawn
		root.use_taa=false;root.use_taa=true;RenderingServer.force_sync()
		check(drawn==aligned and quality(),"actual undrawn TAA history reset with quality unchanged")
	var begin:int=drawn
	for i in 3:await draw()
	var img:=root.get_texture().get_image()
	var r:Vector2=camera.unproject_position(intended)/root.get_visible_rect().size
	check(img!=null and not img.is_empty() and img.get_size()==Vector2i(1280,720) and root.get_camera_3d()==camera and drawn==begin+3 and r.distance_to(Vector2(.5,.5))<.01,"actual full native raster, logical target projected center")
	if failures>0:return
	var file:=out.path_join(label+".png")
	check(img.save_png(file)==OK,"actual native raw PNG "+label)
	rows.append({"label":label,"intended":[intended.x,intended.y,intended.z],"logical_camera":str(camera.global_transform),"logical_render_projection":str(camera.get_camera_transform()),"logical_target_uv":[r.x,r.y],"fov":camera.fov,"flushed":flush,"history_reset":reset_history,"pre_drawn":pre_draw,"start_drawn":begin,"end_drawn":drawn,"phase":drawn%16,"process_start":process_start,"process_end":Engine.get_process_frames(),"quality":{"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name()},"file":label+".png","sha256":FileAccess.get_sha256(file)})
func flush_camera(startup:bool=false)->void:
	var before:int=drawn
	var process_before:int=Engine.get_process_frames()
	var quality_before:bool=quality()
	# Official4.8 Node3D forces queued actual TRANSFORM_CHANGED
	# notification; Camera3D updates rendering transform. The undrawn
	# real process frame allows any normal interpolation/server update.
	camera.force_update_transform()
	await process_frame
	if Engine.get_process_frames()==process_before:await process_frame
	RenderingServer.force_sync()
	var quality_after:bool=quality()
	var process_after:int=Engine.get_process_frames()
	var after:int=drawn
	flush_receipts.append({"startup":startup,"drawn_before":before,"drawn_after":after,"process_before":process_before,"process_after":process_after,"quality_before":quality_before,"quality_after":quality_after,"render_loop_disabled":not RenderingServer.render_loop_enabled})
	if startup:
		# Official main loop may draw once to process pending new RD
		# resources even with presentation disabled. This is setup only,
		# not an aligned diagnostic capture. Record every actual draw.
		check(after>=before and process_after>process_before and quality_before and quality_after and not RenderingServer.render_loop_enabled,"actual startup resource flush before strict camera witness")
	else:
		check(after==before and process_after>process_before and quality_before and quality_after and not RenderingServer.render_loop_enabled,"actual undrawn SceneTree camera transform flush")
func run()->void:
	out=arg("--capture-dir")
	if out.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	RenderingServer.frame_post_draw.connect(on_draw)
	root.use_taa=true;root.msaa_3d=Viewport.MSAA_2X;root.scaling_3d_scale=1.;root.size=Vector2i(1280,720)
	check(quality(),"actual native Forward+ TAA/MSAA2x scale1")
	if failures>0:quit(1);return
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.08,.09,.10);root.add_child(env)
	red=marker(RED_POS,Color(1.,.015,.01));blue=marker(BLUE_POS,Color(.01,.03,1.))
	camera=Camera3D.new();root.add_child(camera);camera.make_current()
	pose(RED_POS,3.8,55.)
	await flush_camera(true)
	for i in 3:await draw()
	paused=true
	await snapshot("actual-old-red",RED_POS,Engine.get_process_frames(),true,false)
	if failures==0:
		# Deliberately reproduce previous held QA failure: no actual
		# SceneTree transform flush between changed logical pose and
		# forced draw. Must retain this raw witness independently.
		var no_process:int=Engine.get_process_frames()
		pose(BLUE_POS,2.4,75.)
		await snapshot("unflushed-logical-blue",BLUE_POS,no_process,false,false)
	if failures==0:
		await flush_camera()
		await snapshot("flushed-actual-blue",BLUE_POS,Engine.get_process_frames(),true,true)
	if failures==0:
		pose(RED_POS,3.8,55.)
		await flush_camera()
		await snapshot("flushed-restored-red",RED_POS,Engine.get_process_frames(),true,true)
	var f:=FileAccess.open(out.path_join("evidence.json"),FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify({"scope":"tiny actual native synthetic camera transport only; no gameplay or grass art", "checks":checks,"failures":failures,"all_drawn":drawn,"flush_receipts":flush_receipts,"rows":rows}, "\t"));f.close()
	quit(1 if failures>0 else 0)
