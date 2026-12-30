extends SceneTree
## Exact current authored stock Irish physical cow orbit candidate, initial tire only.
## Original mapped-seat RED preserved; no target/camera/constraint/score write.
const SOURCE="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed"
const Route=preload("res://tests/showcase_irish_wildlife_orbit_route.gd")
const Clock=preload("res://tests/showcase_capture_clock.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const Receipt=preload("res://tests/showcase_action_release_receipt.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const SPEED:=100./3.6
var g:Node3D
var route_only:=false
var original_render:=true
var receipt_path:=""
var receipt:Dictionary={}
var clock:=Clock.new()
var target:DescentTarget
var out:="";var source:="";var trace_path:=""
var errors:Array[String]=[];var rows:Array[Dictionary]=[];var contacts:Array[Dictionary]=[]
var initial:Dictionary={};var target_witness:Dictionary={};var setup_witness:Dictionary={};var flags:Array[String]=[]
func _initialize()->void:call_deferred("run")
func need(ok:bool,what:String)->bool:
	if not ok:errors.append(what);printerr("FAIL "+what)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func body_entered(body:Node)->void:
	if body==target:contacts.append({"physics_tick":Engine.get_physics_frames(),"target":target.target_id,"source":"RigidBody3D.body_entered","actual_tire_speed_mps":g.tire.linear_velocity.length()})
func target_points()->Array[Vector3]:
	var points:Array[Vector3]=[]
	if is_instance_valid(target.ragdoll):
		for b:RigidBody3D in target.ragdoll.bodies.values():
			for c in b.get_children():
				if c is CollisionShape3D and c.shape!=null:
					var m:Mesh=c.shape.get_debug_mesh()
					if m==null:continue
					var box:=m.get_aabb()
					for i in 8:points.append(c.to_global(box.get_endpoint(i)))
	else:
		for c in target.get_children():
			if c is CollisionShape3D and c.shape!=null:
				var m:Mesh=c.shape.get_debug_mesh()
				if m==null:continue
				var box:=m.get_aabb()
				for i in 8:points.append(c.to_global(box.get_endpoint(i)))
	return points
func projected(cam:Camera3D,points:Array[Vector3])->Dictionary:
	var sz:=cam.get_viewport().get_visible_rect().size;var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var valid:=not points.is_empty()
	for p in points:
		if cam.is_position_behind(p) or -cam.to_local(p).z<=cam.near*1.03:valid=false;continue
		var uv:=cam.unproject_position(p)/sz
		if not uv.is_finite():valid=false;continue
		lo=lo.min(uv);hi=hi.max(uv)
	return {"whole":valid and lo.x>=.045 and lo.y>=.055 and hi.x<=.955 and hi.y<=.945,"height_ratio":hi.y-lo.y if valid else 0.,"width_ratio":hi.x-lo.x if valid else 0.}
func identity()->Dictionary:
	return {"tire":pose(g.tire),"velocity":vec(g.tire.linear_velocity),"spin":vec(g.tire.angular_velocity),"target":pose(target),"score":g.stage_score,"path":g.total_path,"hits":g.career_hits.hits.keys()}
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	var event:Dictionary={}
	if FileAccess.file_exists(trace_path):
		for line in FileAccess.get_file_as_string(trace_path).split("\n",false):
			var e:Variant=JSON.parse_string(line)
			if e is Dictionary and e.get("event")=="wildlife_orbit_enter" and is_instance_valid(target) and e.get("data",{}).get("target")==target.target_id:
				event={"seq":int(e.seq),"physics_tick":int(e.physics_tick),"name":e.event};break
	if DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("scout.json" if route_only else "capture-unverified.json"),FileAccess.WRITE)
		if f!=null:
			var q:Dictionary={"format":1,"source_commit":source,"release_tag":"v0.4.6-preview","availability":"released","public_release_tag_verified":not receipt.is_empty(),"release_receipt":receipt,"release_receipt_sha256":FileAccess.get_sha256(receipt_path),"public_media_eligible":false,"editorial_accepted":false,"camera":"actual automatic source wildlife orbit","camera_type":"impact-orbit","renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"High / native","quality_actual":Receipt.quality(root,setup_witness.get("actual_saved_settings",{})),"flags":flags,"scene":"res://scenes/descent_next_gen.tscn","world":"Stock authored Irish regional terrain","tire":"heavy_truck","seed":62004,"headless_route_only":route_only,"staged":true,"initial":initial,"initial_pose":initial.get("pose",[]),"initial_velocity":initial.get("velocity",[]),"initial_spin":initial.get("spin",[]),"actual_setup":setup_witness,"requested_flags":flags,"target":target_witness,"rows":rows,"frames":rows,"fps":30,"frame_size":[1280,720],"actual_direct_body_entered":contacts,"event":event,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"lens_effects":LensObserver.aggregate(rows),"diagnostics":{"errors":errors,"actual_capture_clock":clock.snapshot() if not route_only else {}},"technical_gate_passed":false,"capture_process_completed":code==0 and errors.is_empty(),"errors":errors}
			f.store_string(JSON.stringify(q,"\t")+"\n")
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render
	print("IRISH STOCK WILDLIFE ORBIT ","COMPLETE" if code==0 and errors.is_empty() else "REJECT"," rows=",rows.size()," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		elif a.begins_with("--capture-release-receipt="):receipt_path=a.trim_prefix("--capture-release-receipt=")
		elif a=="--showcase-headless-route-proof":route_only=true
		elif a.begins_with("--"):flags.append(a)
	if source!=SOURCE or "--irish-mapped-foothills" in flags or "--irish-scale" not in flags or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or route_only!=(DisplayServer.get_name()=="headless") or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120:quit(2);return
	receipt=Receipt.read(receipt_path,source,"v0.4.6-preview")
	if receipt.is_empty() or DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	if not route_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):finish(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("contact_shadows",true,false);settings.set_value("reduce_motion",false,false);settings.set_value("outdoor_atmosphere",0,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 8:await physics_frame
	var prior:CareerProgress=g.career.progress;prior.clean_stars=[3,3,3,3,3,3];prior.clean_scores=[2000,3000,3500,4000,5000,6000];prior.mastery_stars=[3,3,3,3,3,3]
	if not need(g.career.read_only and g._career_set_stage(0,CareerProgress.Mode.CAREER),"Actual Irish stage eligibility fixture only, no saved career awards"):finish(4);return
	g._select_tire(9)
	for i in 8:await physics_frame
	setup_witness={"source_stage":g.biome,"state":g.state,"selected_tire":g.career.selected_id,"actual_tire_mass_kg":g.tire.mass,"actual_world_profile":g.world.regional_profile.get_script().resource_path if g.world.regional_profile!=null else "","actual_mapped_source":g.world.regional_profile is IrishMappedTerrain,"actual_camera_manual":g.camera.manual,"actual_slow_enabled":g.slow_enabled,"actual_camera_reduce_motion":g.camera.reduce_motion,"actual_saved_settings":settings.values.duplicate(true),"actual_explicit_mapped_flag":"--irish-mapped-foothills" in flags}
	if not need(g.state=="READY" and g.career.selected_id=="heavy_truck","Actual current eligible heavy truck ready without fabricated unlock beyond prior-history fixture"):finish(4);return
	if not need(g.world.regional_profile is IrishRegionalTerrain and not g.world.regional_profile is IrishMappedTerrain,"Actual stock authored Irish source profile, not rejected mapped route"):finish(4);return
	if not need(g.camera.manual==0 and g.slow_enabled and not g.camera.reduce_motion,"Actual default automatic director and enabled normal source cinematic comfort settings"):finish(4);return
	for a in g.world.wildlife:
		if a is DescentTarget and a.kind==3 and a.has_meta("career_wildlife_foreground") and not a.broken and a.visible:target=a;break
	if not need(is_instance_valid(target) and is_instance_valid(target.animal_skeleton) and target.collision_layer==2 and target.physical_animal_mass()>100.,"Actual named foreground licensed articulated cow collider"):finish(4);return
	target_witness={"id":target.target_id,"kind":"dairy-cow","actual_source_pose":pose(target),"physical_mass_kg":target.physical_animal_mass(),"actual_skeleton_bones":target.animal_skeleton.get_bone_count(),"actual_source_mesh":"res://assets/models/dairy-cow.glb"}
	var chosen:=Route.choose(g,target)
	if not need(not chosen.is_empty(),"Actual resident source terrain and clear first named animal shape sweep"):finish(4);return
	var before_target:=pose(target);var h:=deg_to_rad(float(chosen.heading_deg));var basis:=Basis(Vector3.UP,-h);var p:Vector3=chosen.start;var v:Vector3=chosen.tangent*SPEED;var spec:Dictionary=g.effective_spec()
	g.aim_slider.value=float(chosen.heading_deg);g.power_slider.value=g.power_slider.max_value;g.launch()
	if not need(g.state=="RUNNING" and g.stage_score==0 and g.career_hits.hits.is_empty() and pose(target)==before_target and g.camera.manual==0,"Actual launch zero score/current target unchanged, automatic director only"):finish(4);return
	var actor:RigidBody3D=g.tire;actor.body_entered.connect(body_entered)
	var spin:=basis.z*(-CareerLaunchProfile.launch_spin(SPEED,float(spec.radius)))
	actor.freeze=true;actor.global_transform=Transform3D(basis,p);g.last_position=p;g.last_x=p.x;g.world.sync_region(p,v)
	actor.freeze=false;actor.linear_velocity=v;actor.angular_velocity=spin;actor.sleeping=false
	initial={"pose":pose(actor),"velocity":vec(v),"spin":vec(spin),"tire_mass_kg":actor.mass,"actual_source_route":chosen,"no_target_write":true,"no_camera_pose_write":true,"staged_speed_kmh":SPEED*3.6}
	if not route_only:
		for layer in root.find_children("*","CanvasLayer",true,false):
			if not layer is CinematicLensFX:layer.visible=false
		var before:=identity();paused=true;RenderingServer.render_loop_enabled=true
		if not need(clock.begin(),"Actual paused capture clock"):finish(4);return
		for i in Clock.WARM_LIMIT:
			await process_frame;var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw;clock.complete_frame(witness,true)
			if clock.ready():break
		if not need(clock.ready() and identity()==before,"Actual paused source-state invariant"):finish(4);return
		paused=false
	for i in 150:
		await process_frame
		if not route_only:
			var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw
			if not need(clock.complete_frame(witness,false),"Actual native draw clock"):break
		if not need(is_instance_valid(actor) and actor.global_position.is_finite() and actor.linear_velocity.is_finite(),"Finite actual staged source tire"):break
		var cam:Camera3D=g.camera;var pos:=actor.global_position;var live:Vector3=target.ragdoll.center_world() if is_instance_valid(target.ragdoll) else target.global_position
		var fit:=Fit.projected(cam,pos,actor.global_basis,float(spec.radius),float(spec.width));var subject:=projected(cam,target_points())
		var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,live,1,[actor.get_rid()]);var clear:=cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		var bones:Array[Dictionary]=[]
		if is_instance_valid(target.ragdoll):
			for b:RigidBody3D in target.ragdoll.bodies.values():bones.append({"id":str(b.name),"pose":pose(b),"velocity":vec(b.linear_velocity),"angular":vec(b.angular_velocity)})
		var row:Dictionary={"index":i,"process_frame":Engine.get_process_frames(),"lens_effects":LensObserver.read(cam,g.lens_fx,g.camera.lens_snapshot()),"physics_tick":Engine.get_physics_frames(),"source_camera_shot":int(g.camera.shot),"manual":int(g.camera.manual),"camera_pose":pose(cam),"camera_fov":cam.fov,"camera_ground_clearance":cam.global_position.y-g.world.height(cam.global_position.x,cam.global_position.z),"tire_pose":pose(actor),"tire_velocity":vec(actor.linear_velocity),"tire_spin":vec(actor.angular_velocity),"tire_whole":fit.full,"tire_height_ratio":fit.bounds.size.y,"animal_center":vec(live),"animal_whole":subject.whole,"animal_height_ratio":subject.height_ratio,"animal_width_ratio":subject.width_ratio,"animal_static_line_clear":clear,"actual_bones":bones,"actual_orbit_active":g.wildlife_orbit.active,"actual_orbit_elapsed":g.wildlife_orbit.elapsed,"actual_lens":g.camera.lens_snapshot(),"actual_time_scale":Engine.time_scale,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"path_m":g.total_path}
		if not route_only:
			var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			if not need(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"Actual source native 720p raster"):break
			var fn:="frame_%04d.png"%i
			if not need(im.save_png(out.path_join(fn))==OK,"Actual raw frame save"):break
			row.merge({"path":fn,"sha256":FileAccess.get_sha256(out.path_join(fn)),"actual_framebuffer":[1280,720],"draw_calls":draws,"primitives":primitives})
		rows.append(row)
	if not need(target.broken and not g.wildlife_orbit.active and is_equal_approx(g.wildlife_orbit.elapsed,4.) and is_equal_approx(Engine.time_scale,1.),"Actual accepted physical target and four-second orbit completes without forced time"):finish(4);return
	if not need(rows.size()==150 and (route_only or clock.complete(150)),"Actual complete 150 process rows / native postdraw clock"):finish(4);return
	finish(0)
