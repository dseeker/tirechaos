extends SceneTree
## Actual natural 100-tire Summit Avalanche, no staged tire, camera or target motion.
## QA isolated fixed-FPS observation of separate next-version optional live group camera, not current release.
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
const GroupFormation=preload("res://scripts/storm_group_formation.gd")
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
	var objects:Dictionary={}
	for body in g.targets+g.fragments:objects[str(body.name)]=[pose(body),vec(body.linear_velocity),vec(body.angular_velocity)]
	return {"active":state,"objects":objects,"tick":g.tick,"hits":g.hits,"score":g.score_base,"elapsed":g.elapsed}
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	var q:Dictionary={"format":1,"source_commit":source,"release_tag":tag,"availability":"next-version-source-candidate","public_media_eligible":false,"public_release_tag_verified":false,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"High / native","settings":settings_values,"flags":flags,"scene":"res://scenes/avalanche.tscn","world":"Summit Avalanche optional source-authored mountain","tire":"mixed-source-default","camera":"Group Formation","camera_type":"formation-drone","actual_optional_group_camera":true,"seed":37419,"staged":false,"actual_source_launch":initial,"initial_capture_camera_pose":initial.get("capture_camera_pose",[]),"initial_velocity":[],"fps":30,"frame_size":[1280,720],"frames":rows,"event":event,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"lens_effects":LensObserver.aggregate(rows),"metrics":metrics,"diagnostics":{"errors":errors,"headless_route_only":route_only,"actual_capture_clock":clock.snapshot() if not route_only else {}},"technical_gate_passed":code==0 and not route_only and errors.is_empty(),"editorial_accepted":false}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("route-proof.json" if route_only else "capture.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(q,"\t")+"\n")
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render
	print("SUMMIT SHOWCASE ", "PASS" if code==0 and errors.is_empty() else "REJECT"," frames=",rows.size()," metrics=",metrics," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func visible_tires(cam:Camera3D)->Array:
	var result:Array=[]
	for body:RigidBody3D in g.active:
		if not body.visible or body.linear_velocity.length()<5. or str(body.name) not in g.group_formation.latched_ids:continue
		var idx:=int(str(body.name).get_slice("_",1))
		var shape:CylinderShape3D=g.tire_shapes[g._variant(idx)]
		var fit:=Fit.projected(cam,body.global_position,body.global_basis,shape.radius,shape.height)
		var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,body.global_position,1,[body.get_rid()])
		var clear:=cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		if fit.full and fit.bounds.size.y>=.018 and clear:
			result.append({"id":str(body.name),"position":vec(body.global_position),"speed_mps":body.linear_velocity.length(),"height_ratio":fit.bounds.size.y,"axle_tilt":absf(body.global_basis.z.y)})
	return result
func read_frame(i:int)->bool:
	var cam:Camera3D=g.camera
	var visible:=visible_tires(cam)
	var actual_group:Dictionary=g.group_formation.snapshot()
	var object_witness:Array=[]
	for body:RigidBody3D in g.targets:
		if not body.visible or cam.is_position_behind(body.global_position) or not cam.is_position_in_frustum(body.global_position):continue
		var m:Dictionary=g.target_meta.get(body,{})
		object_witness.append({"id":m.get("id",""),"kind":m.get("kind",-1),"position":vec(body.global_position),"velocity":vec(body.linear_velocity)})
	var fragment_witness:Array=[]
	for body:RigidBody3D in g.fragments:
		if body.visible and body.linear_velocity.length()>=2. and not cam.is_position_behind(body.global_position) and cam.is_position_in_frustum(body.global_position):
			var parent:RigidBody3D=g.fragment_sources.get(body,null)
			var target_id:int=int(g.target_meta[parent].id) if is_instance_valid(parent) and g.target_meta.has(parent) else -1
			fragment_witness.append({"id":str(body.name),"target_id":target_id,"position":vec(body.global_position),"velocity":vec(body.linear_velocity)})
	var r:Dictionary={"index":i,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"time_scale":Engine.time_scale,"camera_pose":pose(cam),"camera_fov":cam.fov,"observation":{"source_camera":g.camera_mode,"manual_view":g.camera_view,"actual_group":actual_group,"formation_active":actual_group.active,"visible_moving_tires":visible,"objects_in_frustum":object_witness,"fragments_in_frustum":fragment_witness,"active":g.active.size(),"released":g.released,"actual_hit_count":g.hits,"score":g.score_base,"furthest_x":g.furthest_x,"camera_ground_clearance":cam.global_position.y-g.ground_height(cam.global_position.x,cam.global_position.z),"replaying":g.replaying},"lens_effects":LensObserver.read(cam,g.lens_fx,{})}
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
	var multi:=0;var three:=0;var max_speed:=0.;var fragments_seen:=0;var stable:=0;var fast_frames:=0;var max_tilt:=0.;var serials:={};var nearest:Dictionary={};var nearest_tick:=999999
	var destruction:Array=[];var direct:Array=[]
	for r in rows:
		var o:Dictionary=r.observation
		if o.visible_moving_tires.size()>=2:multi+=1
		if o.visible_moving_tires.size()>=3:three+=1
		if o.actual_group.active:serials[o.actual_group.selection_serial]=true
		var fast:=false
		for tire in o.visible_moving_tires:
			max_speed=maxf(max_speed,tire.speed_mps);max_tilt=maxf(max_tilt,tire.axle_tilt)
			if tire.speed_mps>=25.:fast=true
		if fast:fast_frames+=1
		for f in o.fragments_in_frustum:
			if f.target_id==19:fragments_seen+=1;break
		if o.source_camera==GroupFormation.GROUP_LABEL and o.manual_view==6 and o.formation_active and not o.replaying and o.camera_ground_clearance>0.0:stable+=1
	for d in trace_rows():
		if d.physics_tick<lo or d.physics_tick>hi:continue
		if d.event=="target_hit" and d.data.get("direct",false):direct.append(d)
		if d.event in ["crate_fractured","barrel_burst"]:destruction.append(d)
	for hit in direct:
		for burst in destruction:
			if int(hit.data.target)==19 and hit.data.target==burst.data.target and burst.event=="crate_fractured" and abs(int(burst.physics_tick)-int(hit.physics_tick))<=2 and absf(float(hit.data.speed)-24.439868927002)<.01:
				event={"seq":int(hit.seq),"physics_tick":int(hit.physics_tick),"name":"target_hit","actual_destruction":burst};break
		if not event.is_empty():break
	for row in rows:
		if not event.is_empty() and abs(int(row.physics_tick)-int(event.physics_tick))<nearest_tick:nearest=row;nearest_tick=abs(int(row.physics_tick)-int(event.physics_tick))
	var hit_distance:=-1.
	if not nearest.is_empty():
		var at:Array=nearest.observation.actual_group.centroid
		for hit in direct:
			if hit.seq!=event.seq:continue
			var pos:Array=hit.data.position;hit_distance=Vector3(at[0],at[1],at[2]).distance_to(Vector3(pos[0],pos[1],pos[2]));break
	metrics={"actual_hit_group_distance_m":hit_distance,"group_selection_serials":serials.size(),"multi_tire_frames":multi,"three_tire_frames":three,"peak_visible_speed_mps":max_speed,"fast_subject_frames":fast_frames,"projected_moving_fragment_frames":fragments_seen,"formation_frames":stable,"max_visible_axle_tilt":max_tilt,"actual_direct_hit_count":direct.size(),"actual_destruction_count":destruction.size(),"summit_speed_peaks":g.summit_speed_peaks,"true_source_start_end_m":[g.launch_x(),g.field_x()],"actual_terrain_drop_m":g.ground_height(g.launch_x(),0)-g.ground_height(0,0)}
	var ok:=true
	ok=need(stable>=145 and serials.size()==1,"Actual uninterrupted optional public group Formation stable membership") and ok
	ok=need(multi>=60 and three>=30,"Distinct actual multiple moving full tire projections") and ok
	ok=need(max_speed>=27.78 and fast_frames>=15,"Actual high-speed visible natural tires") and ok
	ok=need(not event.is_empty() and hit_distance>=0. and hit_distance<=10. and fragments_seen>=8,"Real same named direct source crate collision near actual group with same-source moving fragments") and ok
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
	if source!="91b1e8ff4128519170bad0758c74d619b8106e08" or tag!="next-version-unassigned" or not candidate_review or actual_public or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120 or route_only!=(DisplayServer.get_name()=="headless") or "--avalanche-summit-run" not in flags or "--dev-all-tires" not in flags or "--avalanche-group-formation-review" not in flags or "--no-avalanche-group-formation-review" in flags:quit(2);return
	if not route_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("reduce_motion",false,false);settings_values=settings.values.duplicate(true)
	g=load("res://scenes/avalanche.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 3:await physics_frame
	if not need(g.select_map(2) and g.summit_active() and g.targets.size()==75 and g.layout.size()==75 and g.budget_used==270 and g.tire_selection.selected_id=="" and g._storm_recordless() and g.group_formation_review,"Actual source optional Summit example and actual group camera opt-in and mixed stock no-records profile"):finish(4);return
	for i in 3:await physics_frame
	g.tire_count=100;g.pattern=1
	if not need(g.begin(),"Actual normal 100 source tire dump"):finish(4);return
	initial={"start_x":g.launch_x(),"start_elevation_m":g.ground_height(g.launch_x(),0),"layout_count":g.layout.size(),"source_pattern":g.pattern,"source_tire_count":g.tire_count,"no_direct_body_mutation":true}
	var manual:=false
	for i in 4500:
		await process_frame
		if g.phase=="RESULTS":break
		if g.phase=="RELEASE" and g.tracked_front_x>=9. and i%6==0:
			var before:=identity()
			for k in 6:
				var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key)
			manual=true
			if not need(identity()==before,"Actual manual camera cycle no physical changes"):finish(4);return
			break
	if not need(manual and g.camera_view==6 and g.released==100 and g.hits==0,"Actual natural source field entry and optional public group C"):finish(4);return
	initial["capture_camera_pose"]=pose(g.camera);initial["capture_source_tick"]=Engine.get_physics_frames();initial["capture_elapsed"]=g.elapsed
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
