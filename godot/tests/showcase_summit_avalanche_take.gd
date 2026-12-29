extends SceneTree
## Actual natural 100-tire Summit Avalanche, no staged tire, camera or target motion.
## QA isolated fixed-FPS observation only; source feature is released optional.
const Clock=preload("res://tests/showcase_capture_clock.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const N:=150
var g:AvalancheGame
var source:=""
var tag:=""
var out:=""
var trace_path:=""
var flags:Array[String]=[]
var route_only:=false
var candidate_review:=false
var actual_public:=false
var errors:Array[String]=[]
var rows:Array[Dictionary]=[]
var clock:=Clock.new()
var original_render:=true
var settings_values:Dictionary={}
var initial:Dictionary={}
var event:Dictionary={}
var metrics:Dictionary={}
var subject:RigidBody3D
func _initialize()->void:call_deferred("run")
func need(ok:bool,what:String)->bool:
	if not ok:errors.append(what);printerr("FAIL "+what)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func trace_rows()->Array[Dictionary]:
	var a:Array[Dictionary]=[]
	if FileAccess.file_exists(trace_path):
		for l in FileAccess.get_file_as_string(trace_path).split("\n",false):
			var d=JSON.parse_string(l)
			if d is Dictionary:a.append(d)
	return a
func identity()->Dictionary:
	var state:Dictionary={}
	for tire in g.active:state[str(tire.name)]=[pose(tire),vec(tire.linear_velocity),vec(tire.angular_velocity)]
	return {"active":state,"tick":g.tick,"hits":g.hits,"score":g.score_base,"elapsed":g.elapsed}
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	var q:Dictionary={"format":1,"source_commit":source,"release_tag":tag,"availability":"unpublished_candidate" if candidate_review or route_only else "released","public_media_eligible":actual_public and not route_only,"public_release_tag_verified":actual_public,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"High / native","settings":settings_values,"flags":flags,"scene":"res://scenes/avalanche.tscn","world":"Summit Avalanche optional source-authored mountain","tire":"mixed-source-default","camera":"Formation Drone","camera_type":"formation-drone","seed":37419,"staged":false,"actual_source_launch":initial,"initial_pose":initial.get("capture_subject_pose",[]),"initial_velocity":initial.get("capture_subject_velocity",[]),"fps":30,"frame_size":[1280,720],"frames":rows,"event":event,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"lens_effects":LensObserver.aggregate(rows),"metrics":metrics,"diagnostics":{"errors":errors,"headless_route_only":route_only,"actual_capture_clock":clock.snapshot() if not route_only else {}},"technical_gate_passed":code==0 and not route_only and errors.is_empty(),"editorial_accepted":false}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("route-proof.json" if route_only else "capture.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(q,"\t")+"\n")
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render
	print("SUMMIT SHOWCASE ", "PASS" if code==0 and errors.is_empty() else "REJECT"," frames=",rows.size()," metrics=",metrics," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func visible_tires(cam:Camera3D)->Array:
	var result:Array=[]
	for body:RigidBody3D in g.active:
		if not body.visible or body.linear_velocity.length()<5.:continue
		var idx:=int(str(body.name).get_slice("_",1))
		var shape:CylinderShape3D=g.tire_shapes[g._variant(idx)]
		var fit:=Fit.projected(cam,body.global_position,body.global_basis,shape.radius,shape.height)
		if fit.full and fit.bounds.size.y>=.018:
			result.append({"id":str(body.name),"position":vec(body.global_position),"speed_mps":body.linear_velocity.length(),"height_ratio":fit.bounds.size.y,"axle_tilt":absf(body.global_basis.z.y)})
	return result
func read_frame(i:int)->bool:
	var cam:Camera3D=g.camera
	var visible:=visible_tires(cam)
	var subject_live:=is_instance_valid(g.formation_subject) and g.formation_subject in g.active
	var object_witness:Array=[]
	for body:RigidBody3D in g.targets:
		if not body.visible or cam.is_position_behind(body.global_position) or not cam.is_position_in_frustum(body.global_position):continue
		var m:Dictionary=g.target_meta.get(body,{})
		object_witness.append({"id":m.get("id",""),"kind":m.get("kind",-1),"position":vec(body.global_position),"velocity":vec(body.linear_velocity)})
	var fragment_witness:Array=[]
	for body:RigidBody3D in g.fragments:
		if body.visible and body.linear_velocity.length()>=2. and not cam.is_position_behind(body.global_position) and cam.is_position_in_frustum(body.global_position):
			fragment_witness.append({"id":str(body.name),"position":vec(body.global_position),"velocity":vec(body.linear_velocity)})
	var r:Dictionary={"index":i,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"time_scale":Engine.time_scale,"camera_pose":pose(cam),"camera_fov":cam.fov,"observation":{"source_camera":g.camera_mode,"manual_view":g.camera_view,"formation_active":g.formation.active,"subject":str(g.formation_subject.name) if subject_live else "","subject_position":vec(g.formation_subject.global_position) if subject_live else [],"subject_speed_mps":g.formation_subject.linear_velocity.length() if subject_live else 0.,"visible_moving_tires":visible,"objects_in_frustum":object_witness,"fragments_in_frustum":fragment_witness,"active":g.active.size(),"released":g.released,"actual_hit_count":g.hits,"score":g.score_base,"furthest_x":g.furthest_x,"camera_ground_clearance":cam.global_position.y-g.ground_height(cam.global_position.x,cam.global_position.z),"replaying":g.replaying},"lens_effects":LensObserver.read(cam,g.lens_fx,{})}
	if not route_only:
		var im:=root.get_texture().get_image()
		var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if not need(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"Actual 720p source raster"):return false
		var fn:="frame_%04d.png"%i
		if not need(im.save_png(out.path_join(fn))==OK,"Actual raw frame save"):return false
		r.merge({"path":fn,"sha256":FileAccess.get_sha256(out.path_join(fn)),"actual_framebuffer":[1280,720],"draw_calls":draws,"primitives":primitives})
	rows.append(r);return true
func verify()->bool:
	if not need(rows.size()==N,"Actual complete 150-frame route"):return false
	var lo:int=rows[0].physics_tick;var hi:int=rows[-1].physics_tick
	var multi:=0;var three:=0;var max_speed:=0.;var fragments_seen:=0;var stable:=0;var fast_frames:=0;var max_tilt:=0.
	var destruction:Array=[];var direct:Array=[]
	for r in rows:
		var o:Dictionary=r.observation
		if o.visible_moving_tires.size()>=2:multi+=1
		if o.visible_moving_tires.size()>=3:three+=1
		if o.subject_speed_mps>=25.:fast_frames+=1
		for tire in o.visible_moving_tires:
			max_speed=maxf(max_speed,tire.speed_mps);max_tilt=maxf(max_tilt,tire.axle_tilt)
		if not o.fragments_in_frustum.is_empty():fragments_seen+=1
		if o.source_camera=="FORMATION DRONE" and o.manual_view==1 and o.formation_active and not o.replaying and o.camera_ground_clearance>0.0:stable+=1
	for d in trace_rows():
		if d.physics_tick<lo or d.physics_tick>hi:continue
		if d.event=="target_hit" and d.data.get("direct",false):direct.append(d)
		if d.event in ["crate_fractured","barrel_burst"]:destruction.append(d)
	for hit in direct:
		for burst in destruction:
			if hit.data.target==burst.data.target and abs(int(burst.physics_tick)-int(hit.physics_tick))<=2 and float(hit.data.speed)>=20.:
				event={"seq":int(hit.seq),"physics_tick":int(hit.physics_tick),"name":"target_hit","actual_destruction":burst};break
		if not event.is_empty():break
	metrics={"multi_tire_frames":multi,"three_tire_frames":three,"peak_visible_speed_mps":max_speed,"fast_subject_frames":fast_frames,"projected_moving_fragment_frames":fragments_seen,"formation_frames":stable,"max_visible_axle_tilt":max_tilt,"actual_direct_hit_count":direct.size(),"actual_destruction_count":destruction.size(),"summit_speed_peaks":g.summit_speed_peaks,"true_source_start_end_m":[g.launch_x(),g.field_x()],"actual_terrain_drop_m":g.ground_height(g.launch_x(),0)-g.ground_height(0,0)}
	var ok:=true
	ok=need(stable==N,"One actual uninterrupted public Formation Drone composition") and ok
	ok=need(multi>=60 and three>=30,"Distinct actual multiple moving full tire projections") and ok
	ok=need(max_speed>=27.78 and fast_frames>=15,"Actual high-speed visible natural tires") and ok
	ok=need(not event.is_empty() and fragments_seen>=8,"Real direct target collision plus same-target physical destruction and visible fragments") and ok
	ok=need(route_only or clock.complete(N),"Actual 600 tick and 150 postdraw cadence") and ok
	return ok
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--capture-release-tag="):tag=a.trim_prefix("--capture-release-tag=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		elif a=="--showcase-headless-route-proof":route_only=true
		elif a=="--candidate-review":candidate_review=true
		elif a=="--showcase-public-release-verified":actual_public=true
		elif a.begins_with("--"):flags.append(a)
	if source!="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed" or tag!="v0.4.6-preview" or not candidate_review or actual_public or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120 or route_only!=(DisplayServer.get_name()=="headless") or "--avalanche-summit-run" not in flags or "--dev-all-tires" not in flags:quit(2);return
	if not route_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("reduce_motion",false,false);settings_values=settings.values.duplicate(true)
	g=load("res://scenes/avalanche.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 3:await physics_frame
	if not need(g.select_map(2) and g.summit_active() and g.targets.size()==75 and g.layout.size()==75 and g.budget_used==270 and g.tire_selection.selected_id=="" and g._storm_recordless(),"Actual released optional Summit example and mixed stock no-records profile"):finish(4);return
	for i in 3:await physics_frame
	g.tire_count=100;g.pattern=1
	if not need(g.begin(),"Actual normal 100 source tire dump"):finish(4);return
	initial={"start_x":g.launch_x(),"start_elevation_m":g.ground_height(g.launch_x(),0),"layout_count":g.layout.size(),"source_pattern":g.pattern,"source_tire_count":g.tire_count,"no_direct_body_mutation":true}
	var manual:=false;var acquired:=false
	for i in 4500:
		await process_frame
		if g.phase=="RESULTS":break
		if g.phase!="RELEASE":continue
		if not manual and g.tracked_front_x>=-180.:
			var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key);manual=true
		if manual and is_instance_valid(g.formation_subject) and g.camera_view==1 and g.formation.active and g.hits==0:
			var body:RigidBody3D=g.formation_subject
			if body.global_position.x>=-65. and body.global_position.x<=-15. and body.linear_velocity.length()>=25. and g.released==100 and g.active.size()>=20 and visible_tires(g.camera).size()>=2:
				subject=body;acquired=true;break
		if i%150==0:print("SUMMIT SEEK frame=",i," elapsed=",g.elapsed," front=",g.tracked_front_x," hits=",g.hits," active=",g.active.size()," manual=",manual)
	if not need(acquired,"Natural real front high-speed subject before first physical impact"):finish(4);return
	initial["capture_subject"]=str(subject.name);initial["capture_subject_pose"]=pose(subject);initial["capture_subject_velocity"]=vec(subject.linear_velocity);initial["capture_source_tick"]=Engine.get_physics_frames();initial["capture_elapsed"]=g.elapsed
	if not route_only:
		var before:=identity();paused=true;RenderingServer.render_loop_enabled=true
		if not need(clock.begin(),"Actual paused fixed-FPS editor capture clock"):finish(4);return
		for i in Clock.WARM_LIMIT:
			await process_frame;var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw;clock.complete_frame(witness,true)
			if clock.ready():break
		if not need(clock.ready() and identity()==before,"Actual paused source-state invariant"):finish(4);return
		paused=false
	for i in N:
		await process_frame
		if not route_only:
			var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw
			if not need(clock.complete_frame(witness,false),"Actual native draw clock"):break
		if not read_frame(i):break
	g.trace.close();finish(0 if verify() else 1)
