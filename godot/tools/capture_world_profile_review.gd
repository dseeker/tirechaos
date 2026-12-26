extends SceneTree
## Actual shipped-profile scene inspection, not gameplay footage. The parked
## tire stays at its real starting seat; moving the camera loads the same
## world/stream resources used in play. No score, terrain or profile edits.
var output:=""
var source_sha:=""
var stage:=0
var game:Node3D
var cam:Camera3D
var start:Vector3
var radius:=0.0
var rows:Array=[]
const NAMES:=["Irish Meadows","Highland","Dolomite","Caldera","Swiss Alps","Everest"]
func _initialize()->void:call_deferred("run")
func wait_ticks(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func bounds()->Array:
	if stage<=3:return game.world.physical_bounds()
	var dem=SwissTerrain.DEM if stage==4 else EverestTerrain.DEM
	var lo:Vector2=dem.origin_m
	var hi:Vector2=lo+Vector2(dem.dimensions-Vector2i.ONE)*dem.spacing_m
	return [lo.x,hi.x,lo.y,hi.y]
func terrain_point(x:float,z:float)->Vector3:return Vector3(x,game.world.height(x,z),z)
func focus(p:Vector3)->void:
	if stage<=3:game.world.sync_region(p)
	else:game.world.request_chunks(p)
func find_flank(sign_z:float)->Vector3:
	# Choose a deterministic, valid point in each flank of the actual map,
	# lower than the seat. No claim these are natural trajectory endpoints.
	var b:=bounds()
	var span_x:float=b[1]-b[0];var span_z:float=b[3]-b[2]
	var best:=Vector3.INF;var score:=-INF
	for i in 12:
		var angle:=sign_z*(float(i)+1.0)*PI/13.0
		for distance in [0.15,0.28,0.42]:
			var x:=start.x+cos(angle)*span_x*float(distance)
			var z:=start.z+sin(angle)*span_z*float(distance)
			if x<b[0]+span_x*.04 or x>b[1]-span_x*.04 or z<b[2]+span_z*.04 or z>b[3]-span_z*.04:continue
			var p:=terrain_point(x,z)
			if game.world.outside_map(p) or p.y>=start.y-2.0:continue
			var travel:=Vector2(x-start.x,z-start.z).length()
			var normal:Vector3=game.world.normal_at(x,z)
			# Prefer steep but inspectable terrain around 25–55% downslope,
			# well inside the playable boundary and separate from launch.
			var merit:=travel*.025+minf(start.y-p.y,700.0)*.20+normal.y*20.0
			if merit>score:best=p;score=merit
	return best
func snap(label:String,site:Vector3,eye:Vector3,look:Vector3,fov:float)->bool:
	if not eye.is_finite() or not look.is_finite() or eye.distance_to(look)<.1:return false
	cam.global_position=eye;cam.look_at(look);cam.fov=fov;cam.far=15000.0 if stage>=4 else 8000.0
	RenderingServer.render_loop_enabled=true
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var path:=output.path_join(label+".png")
	var error:=image.save_png(path)
	RenderingServer.render_loop_enabled=false
	var current:Vector3=game.tire.global_position
	rows.append({"label":label,"site":vec(site),"camera_position":vec(cam.global_position),"camera_forward":vec(-cam.global_transform.basis.z),"fov":cam.fov,"look":vec(look),"size":[image.get_width(),image.get_height()],"tire_position":vec(current),"state":game.state,"sha256":FileAccess.get_sha256(path),"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)})
	print("PROFILE COVERAGE ",label," site=",site," eye=",eye," shot=",image.get_size()," tire_delta=",start.distance_to(current)," save=",error)
	return error==OK and image.get_width()>=480 and image.get_height()>=270 and current.distance_to(start)<.001 and game.state=="READY"
func flank_view(label:String,site:Vector3)->bool:
	if not site.is_finite():return false
	focus(site)
	await wait_ticks(4)
	site=terrain_point(site.x,site.z)
	var normal:Vector3=game.world.normal_at(site.x,site.z)
	var down:=Vector3(normal.x,0,normal.z).normalized()
	if down.length_squared()<.2:down=Vector3.RIGHT
	var side:=Vector3(-down.z,0,down.x)
	var range_m:=28.0 if stage==0 else 45.0 if stage==1 else 65.0
	var eye:=site-down*range_m*.60+side*range_m*.22+Vector3.UP*range_m*.40
	eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+maxf(2.0,range_m*.18))
	var look:=site+down*range_m*.68
	look.y=game.world.height(look.x,look.z)+range_m*.045
	return await snap(label,site,eye,look,65.0)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--audit-stage="):stage=clampi(arg.trim_prefix("--audit-stage=").to_int(),0,5)
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--capture-source-sha="):source_sha=arg.trim_prefix("--capture-source-sha=")
	if output.is_empty() or source_sha.length()!=40 or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or not WorldPreviewProfile.active() or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
		push_error("coverage requires exact native Forward+ and world preview");quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	root.msaa_3d=Viewport.MSAA_2X
	if stage<=3:
		game=load("res://scenes/descent_next_gen.tscn").instantiate()
		root.add_child(game)
		await wait_ticks(4)
		game.career.read_only=true
		for i in range(stage):
			game.career.progress.clean_stars[i]=2
			game.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
		if stage>0 and not game._career_set_stage(stage,CareerProgress.Mode.CAREER):push_error("coverage stage unavailable");quit(3);return
		await wait_ticks(5)
		cam=game.camera
	else:
		var runtime:=CareerRuntime.new()
		runtime.read_only=true
		for i in range(stage):
			runtime.progress.clean_stars[i]=2
			runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
		runtime.progress.selected_tire="suv" if stage==4 else "tractor"
		runtime.selected_id=runtime.progress.selected_tire
		set_meta("swiss_stage_runtime" if stage==4 else "everest_stage_runtime",runtime)
		game=load("res://scenes/swiss_nextgen_stage.tscn" if stage==4 else "res://scenes/everest_nextgen_stage.tscn").instantiate()
		root.add_child(game)
		await wait_ticks(5)
		if stage==4:game.select_release(3)
		await wait_ticks(5)
		cam=game.director
	if not is_instance_valid(game.tire) or not is_instance_valid(cam) or game.state!="READY" or not game.tire.freeze:push_error("coverage parked tire/camera missing");quit(4);return
	game.set_process(false);game.set_physics_process(false)
	cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	hide_canvas(root)
	start=game.tire.global_position
	radius=game.radius if stage>=4 else float(game.effective_spec().radius)
	var distance:=33.0 if stage<=1 else 48.0 if stage<=3 else 62.0
	var eye:=start+Vector3(-distance*.55,distance*.50,distance*.25)
	eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+distance*.32)
	var look:=start+Vector3(distance*4.8,0,0)
	look.y=game.world.height(look.x,look.z)+distance*.13
	var ok:=await snap("01-launch-wide",start,eye,look,65.0)
	var near_distance:=maxf(2.4,radius*3.1)
	eye=start+Vector3(-near_distance*.72,near_distance*.42,near_distance*.75)
	eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+.68)
	look=start+Vector3(near_distance*.36,0,0)
	ok=(await snap("02-launch-ground",start,eye,look,63.0)) and ok
	var left:=find_flank(-1.0);var right:=find_flank(1.0)
	ok=(await flank_view("03-flank-left",left)) and ok
	ok=(await flank_view("04-flank-right",right)) and ok
	if stage==5:
		var candidate:=EverestScenicVista.FLAG in OS.get_cmdline_user_args()
		if is_instance_valid(game.world.scenic_vista)!=candidate:
			push_error("scenic vista activation mismatch");quit(7);return
	var manifest:={"scenic_vista":is_instance_valid(game.world.scenic_vista) if stage==5 else false,"schema":1,"source_commit":source_sha,"stage":stage,"stage_name":NAMES[stage],"scene":game.scene_file_path,"capture_kind":"parked tire; camera-only actual scene inspection, not gameplay run","renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"physical_units":true,"profile_active":WorldPreviewProfile.active(),"profile_flags":Array(WorldPreviewProfile.selected()),"bounds":bounds(),"start_tire":vec(start),"radius_m":radius,"shots":rows}
	var file:=FileAccess.open(output.path_join("coverage.json"),FileAccess.WRITE)
	if file==null:quit(5);return
	file.store_string(JSON.stringify(manifest,"\t")+"\n");file.close()
	RenderingServer.render_loop_enabled=true
	quit(0 if ok and rows.size()==4 else 6)
