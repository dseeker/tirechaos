extends SceneTree
## Actual public free-explore shoreline placement and normal legal launch.
## No QA direct tire/terrain/target/camera/score/velocity manipulation.
const Clock=preload("res://tests/showcase_capture_clock.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const N:=150
const POND:=0
var g:Node3D
var actor:TireDeformableBody
var source:=""
var tag:=""
var out:=""
var trace_path:=""
var view_name:=""
var manual:=0
var flags:Array[String]=[]
var route_only:=false
var candidate_review:=false
var errors:Array[String]=[]
var rows:Array[Dictionary]=[]
var clock:=Clock.new()
var original_render:=true
var settings_values:Dictionary={}
var initial:Dictionary={}
var actual_pond:Dictionary={}
var event:Dictionary={}
var metrics:Dictionary={}
func _initialize()->void:call_deferred("run")
func need(ok:bool,what:String)->bool:
	if not ok:errors.append(what);printerr("FAIL "+what)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func xy(v:Vector2)->Array:return [v.x,v.y]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func ticks(n:int)->void:
	for i in n:await physics_frame
func trace_rows()->Array[Dictionary]:
	var a:Array[Dictionary]=[]
	if FileAccess.file_exists(trace_path):
		for l in FileAccess.get_file_as_string(trace_path).split("\n",false):
			var d=JSON.parse_string(l)
			if d is Dictionary:a.append(d)
	return a
func identity()->Dictionary:
	return {"pose":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"score":g.stage_score,"path":g.path_length,"hits":g.hit_ids.keys(),"elapsed":g.elapsed,"entries":g.tarns.water_entries,"skips":g.tarns.water_skips}
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	var q:Dictionary={"format":1,"source_commit":source,"release_tag":tag,"availability":"unpublished_candidate","public_media_eligible":false,"public_release_tag_verified":false,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"High / native","settings":settings_values,"flags":flags,"scene":"res://scenes/swiss_nextgen_stage.tscn","world":"Swiss true-scale measured terrain, actual authored shallow pond","tire":"suv","camera":view_name,"camera_type":view_name,"seed":62002,"staged":false,"actual_source_launch":initial,"initial_pose":initial.get("pose",[]),"initial_velocity":initial.get("velocity",[]),"actual_source_pond":actual_pond,"fps":30,"frame_size":[1280,720],"frames":rows,"event":event,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"lens_effects":LensObserver.aggregate(rows),"metrics":metrics,"diagnostics":{"errors":errors,"headless_route_only":route_only,"actual_capture_clock":clock.snapshot() if not route_only else {}},"technical_gate_passed":code==0 and not route_only and errors.is_empty(),"editorial_accepted":false}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("route-proof.json" if route_only else "capture.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(q,"\t")+"\n")
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render
	if is_instance_valid(g) and g.career!=null:g.career.cancel()
	print("SWISS POND PUBLIC EXPLORE ", "PASS" if code==0 and errors.is_empty() else "REJECT"," frames=",rows.size()," metrics=",metrics," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func choose_bank()->Dictionary:
	var site:Dictionary=g.world.ponds[POND];var c:Vector2=site.center;var r:float=site.radius;var spec:Dictionary=CareerTireArt.lookup("suv")
	var best:=-INF;var chosen:Dictionary={}
	for i in 8:
		var a:=TAU*float(i)/8.;var d:=Vector2(cos(a),sin(a));var start:=c-d*(r+4.);var end:=c+d*(r+4.)
		if not FreeExplorePlacement.unsafe(g.world,start,spec).is_empty() or g.world.water_site_at(start.x,start.y)>=0:continue
		var slope:float=g.world.height(start.x,start.y)-g.world.height(end.x,end.y)
		if slope>best:
			best=slope;chosen={"point":start,"direction":d,"slope":slope,"heading":fposmod(rad_to_deg(atan2(d.x,-d.y)),360.)}
	return chosen
func read_frame(i:int)->bool:
	var cam:Camera3D=g.director;var p:=actor.global_position;var site:Dictionary=g.world.ponds[POND]
	var fit:=Fit.projected(cam,p,actor.global_basis,float(g.radius),float(g.spec.width))
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,p,1|2|4,[actor.get_rid()])
	var clear:=cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var center:Vector2=site.center;var radius:float=site.radius
	var water_points:=0
	for x:float in [-.8,-.4,0.,.4,.8]:
		for y:float in [-.8,-.4,0.,.4,.8]:
			var q:=center+Vector2(x,y)*radius
			if g.world.water_site_at(q.x,q.y)!=POND:continue
			var w:=Vector3(q.x,float(site.level),q.y)
			if not cam.is_position_behind(w) and cam.is_position_in_frustum(w):water_points+=1
	var splash:Array=[]
	for b in g.tarns.splashes:
		if b is LakeSplash and is_instance_valid(b):
			var ss:Dictionary=b.textured_snapshot();ss["position"]=vec(b.global_position);splash.append(ss)
	var ring_count:=0;var shader_path:=""
	if not route_only and POND<g.tarns.materials.size():
		var mat:ShaderMaterial=g.tarns.materials[POND]
		if is_instance_valid(mat) and is_instance_valid(mat.shader):
			shader_path=mat.shader.resource_path
			var count:Variant=mat.get_shader_parameter("impact_count")
			if count is int or count is float:ring_count=int(count)
	var r:Dictionary={"index":i,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"time_scale":Engine.time_scale,"camera_pose":pose(cam),"camera_fov":cam.fov,"observation":{"source_camera":EverestScaleDirector.NAMES[g.director.view],"manual_view":g.director.manual_view,"position":vec(p),"velocity":vec(actor.linear_velocity),"speed_mps":actor.linear_velocity.length(),"spin":vec(actor.angular_velocity),"full":fit.full,"height_ratio":fit.bounds.size.y,"line_clear":clear,"camera_ground_clearance_m":cam.global_position.y-g.world.height(cam.global_position.x,cam.global_position.z),"active_water_site":g.tarns.active_site,"actual_water_entries":g.tarns.water_entries,"actual_water_skips":g.tarns.water_skips,"water_site_at_tire":g.world.water_site_at(p.x,p.z),"pond_projected_water_surface_points":water_points,"actual_water_shader":shader_path,"actual_source_ripple_count":ring_count,"actual_source_splash":splash,"actual_path_m":g.path_length,"score":g.stage_score},"lens_effects":LensObserver.read(cam,g.lens_fx,g.director.optic.snapshot())}
	if not route_only:
		var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if not need(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"Actual source native 720p"):return false
		var fn:="frame_%04d.png"%i
		if not need(im.save_png(out.path_join(fn))==OK,"Actual actual raw PNG"):return false
		r.merge({"path":fn,"sha256":FileAccess.get_sha256(out.path_join(fn)),"actual_framebuffer":[1280,720],"draw_calls":draws,"primitives":primitives})
	rows.append(r);return true
func verify()->bool:
	if not need(rows.size()==N,"Actual complete 150-frame route"):return false
	var lo:int=rows[0].physics_tick;var hi:int=rows[-1].physics_tick
	var entered:Dictionary={};var exited:Dictionary={}
	for e in trace_rows():
		if e.physics_tick<lo or e.physics_tick>hi:continue
		if e.event=="water_entry" and int(e.data.pond)==POND and entered.is_empty():entered=e
		if e.event=="water_exit" and int(e.data.pond)==POND and not entered.is_empty() and e.physics_tick>entered.physics_tick:exited=e;break
	var whole:=0;var close:=0;var stable:=0;var wet_frames:=0;var pond_visible:=0;var splash_frames:=0;var ripple_frames:=0;var post_dry:=0;var exit_path:=-1.;var final_path:=0.
	for row in rows:
		var o:Dictionary=row.observation;final_path=float(o.actual_path_m)
		if o.full and o.line_clear:whole+=1
		if o.height_ratio>=.09 and o.height_ratio<=.85:close+=1
		if o.manual_view==manual and o.source_camera==("SKATE CAM" if manual==3 else "FORMATION DRONE") and o.camera_ground_clearance_m>.3 and is_equal_approx(row.time_scale,1.):stable+=1
		if o.active_water_site==POND:wet_frames+=1
		if o.pond_projected_water_surface_points>=3:pond_visible+=1
		if o.actual_source_ripple_count>0:ripple_frames+=1
		for s in o.actual_source_splash:
			if s.enabled and s.actual_water_entry_record and s.visible_drops+s.visible_mist+s.visible_entry_sheet>0:splash_frames+=1;break
		if not exited.is_empty() and row.physics_tick>=exited.physics_tick and o.active_water_site<0 and o.water_site_at_tire!=POND:
			if exit_path<0.:exit_path=float(o.actual_path_m)
			if o.speed_mps>2.:post_dry+=1
	var continued:=final_path-exit_path if exit_path>=0. else 0.
	var ok:=true
	ok=need(not entered.is_empty() and float(entered.data.speed_mps)>=5.5 and not exited.is_empty(),"Actual physical source water entry and dry exit same authored pond") and ok
	if not entered.is_empty():event={"seq":int(entered.seq),"physics_tick":int(entered.physics_tick),"name":"water_entry","actual_exit":exited}
	ok=need(wet_frames>=5 and post_dry>=8 and continued>3.,"Actual moving tire continues on dry terrain after pond") and ok
	ok=need(stable>=145 and whole>=113 and close>=90 and pond_visible>=20,"Actual continuous public camera with clear whole tire and real pond in sensor") and ok
	ok=need(route_only or (clock.complete(N) and splash_frames>=5 and ripple_frames>=10),"Native source genuine textured splash and water ripple shader actual readback") and ok
	metrics={"water_entry":entered,"water_exit":exited,"wet_frames":wet_frames,"post_dry_moving_frames":post_dry,"actual_path_after_exit_m":continued,"whole_tire_frames":whole,"close_tire_frames":close,"selected_camera_frames":stable,"projected_pond_frames":pond_visible,"actual_native_splash_frames":splash_frames,"actual_native_ripple_frames":ripple_frames}
	return ok
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--capture-release-tag="):tag=a.trim_prefix("--capture-release-tag=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		elif a.begins_with("--showcase-view="):view_name=a.trim_prefix("--showcase-view=")
		elif a=="--showcase-headless-route-proof":route_only=true
		elif a=="--candidate-review":candidate_review=true
		elif a.begins_with("--"):flags.append(a)
	manual=3 if view_name=="skate" else (1 if view_name=="formation-drone" else 0)
	if source!="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed" or tag!="v0.4.6-preview" or not candidate_review or manual==0 or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120 or route_only!=(DisplayServer.get_name()=="headless") or "--true-scale-swiss" not in flags:quit(2);return
	if not route_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("contact_shadows",true,false);settings.set_value("reduce_motion",false,false);settings.set_value("outdoor_atmosphere",0,false);settings_values=settings.values.duplicate(true)
	# Same ephemeral exploration setup and stage-runtime carry used by actual Descent handoff.
	# No unlock/history fabrication; all tire selection comes from the source exploration runtime.
	var explore_runtime:=CareerRuntime.new();explore_runtime.setup_exploration()
	if not need(explore_runtime.select(CareerProgress.TIRE_IDS.find("suv")),"Actual exploration runtime selects SUV without career award"):finish(4);return
	explore_runtime.start_stage();set_meta("swiss_stage_runtime",explore_runtime)
	g=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(12)
	if not need(g.career==explore_runtime and not has_meta("swiss_stage_runtime"),"Actual Swiss source consumes exploration runtime carry"):finish(4);return
	if not need(g.state=="READY" and g.career.exploring() and g.career.read_only and g.world.ponds.size()==4 and g.selected_tire_id=="suv","Actual public free-explore eligible surveyed stage and four authored ponds"):finish(4);return
	# The source exploration scene opens its map panel on ready. Close it
	# through the actual public F7 handler before its modal input gate can
	# consume the subsequent genuine heading and camera controls.
	if not need(is_instance_valid(g.exploration_panel) and g.exploration_panel.visible,"Actual exploration map initially open"):finish(4);return
	var close_key:=InputEventKey.new();close_key.keycode=KEY_F7;close_key.pressed=true;g._unhandled_input(close_key)
	if not need(not g.exploration_panel.visible,"Actual public F7 closed map before driving input"):finish(4);return
	var bank:=choose_bank()
	if not need(not bank.is_empty(),"Actual source dry safe downhill bank candidate"):finish(4);return
	var desired:float=bank.heading
	var steps:=roundi(rad_to_deg(angle_difference(deg_to_rad(g.heading),deg_to_rad(desired)))/5.)
	for i in absi(steps):
		var key:=InputEventKey.new();key.keycode=KEY_D if steps>0 else KEY_A;key.pressed=true;g._unhandled_input(key)
	if not need(absf(angle_difference(deg_to_rad(g.heading),deg_to_rad(desired)))<.02,"Actual public heading input before placement"):finish(4);return
	var placed:Dictionary=await g.explore_place(bank.point,"suv")
	if not need(placed.get("ok",false),"Actual public exploration placement confirmed by real source terrain rays and shape"):finish(4);return
	var site:Dictionary=g.world.ponds[POND];actual_pond={"id":POND,"center":xy(site.center),"radius_m":site.radius,"depth_m":site.depth,"water_level":site.level,"actual_public_placement_pose":pose(g.tire),"actual_seat":vec(placed.position),"ground_y":placed.ground_y,"normal_y":placed.normal_y,"downhill_bank_direction":xy(bank.direction),"actual_source_bank_slope":bank.slope}
	for i in manual:
		var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key)
	for i in 30:await process_frame
	var power:=CareerLaunchProfile.speed_range(g.spec).y
	if not need(g.launch(power,desired) and g.director.manual_view==manual and g.stage_score==0 and g.hit_ids.is_empty(),"Actual public legal max-speed SUV launch from confirmed free-explore bank"):finish(4);return
	actor=g.tire;initial={"pose":pose(actor),"velocity":vec(actor.linear_velocity),"no_direct_body_mutation":true,"actual_public_explore_placement":true,"actual_power":power,"actual_heading":desired}
	var acquired:=false
	for i in 90:
		await process_frame
		var c:Vector2=site.center;var p2:=Vector2(actor.global_position.x,actor.global_position.z)
		var fit:=Fit.projected(g.director,actor.global_position,actor.global_basis,float(g.radius),float(g.spec.width))
		if g.tarns.water_entries==0 and p2.distance_to(c)<=float(site.radius)+3. and actor.linear_velocity.length()>=5.5 and fit.full and fit.bounds.size.y>=.09:acquired=true;break
	if not need(acquired,"Natural ongoing shoreline approach with readable tire before actual water entry"):finish(4);return
	if not route_only:
		var before:=identity();paused=true;RenderingServer.render_loop_enabled=true
		if not need(clock.begin(),"Actual paused capture clock"):finish(4);return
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
