extends SceneTree
## Actual released source Caldera generator and finite physical catalogue
## response. No collision/target/score/camera pose staging. The only staged
## state is initial tire pose, velocity, spin after a legal launch.
const Route=preload("res://tests/showcase_caldera_equipment_route.gd")
const Clock=preload("res://tests/showcase_capture_clock.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const TARGET_ID:="B3-EXP-00-02"
const CATALOG:="field_generator"
const SPEED:=110./3.6
const N:=150
var g:Node3D
var target:DescentTarget
var actor:TireDeformableBody
var source:=""
var tag:=""
var out:=""
var trace_path:=""
var route_only:=false
var candidate_review:=false
var flags:Array[String]=[]
var errors:Array[String]=[]
var rows:Array[Dictionary]=[]
var collisions:Array[Dictionary]=[]
var clock:=Clock.new()
var original_render:=true
var settings_values:Dictionary={}
var initial:Dictionary={}
var target_witness:Dictionary={}
var event:Dictionary={}
var metrics:Dictionary={}
var actual_sun:Dictionary={}
var panel_stats:Dictionary={}
var fragment_refs:Dictionary={}
var last_id:=0
func _initialize()->void:call_deferred("run")
func need(ok:bool,what:String)->bool:
	if not ok:errors.append(what);printerr("FAIL "+what)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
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
	return {"pose":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"score":g.stage_score,"path":g.total_path,"hits":g.career_hits.hits.keys(),"time":g.time,"target_pose":pose(target),"target_broken":target.broken}
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	var q:Dictionary={"format":1,"source_commit":source,"release_tag":tag,"availability":"unpublished_candidate","public_media_eligible":false,"public_release_tag_verified":false,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"High / native","settings":settings_values,"flags":flags,"scene":"res://scenes/descent_next_gen.tscn","world":"Caldera erosion / authored source volcanic region","tire":"suv","camera":"Skate","camera_type":"skate","seed":1447,"staged":true,"initial_pose":initial.get("pose",[]),"initial_velocity":initial.get("velocity",[]),"initial_spin":initial.get("spin",[]),"actual_sun":actual_sun,"staged_witness":initial,"actual_target":target_witness,"actual_direct_body_entered":collisions,"actual_fragments":panel_stats,"fps":30,"frame_size":[1280,720],"frames":rows,"event":event,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"lens_effects":LensObserver.aggregate(rows),"metrics":metrics,"diagnostics":{"errors":errors,"headless_route_only":route_only,"actual_capture_clock":clock.snapshot() if not route_only else {}},"technical_gate_passed":code==0 and not route_only and errors.is_empty(),"editorial_accepted":false}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("route-proof.json" if route_only else "capture.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(q,"\t")+"\n")
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render
	if is_instance_valid(g) and g.career!=null:g.career.cancel()
	print("CALDERA SOURCE EQUIPMENT ", "PASS" if code==0 and errors.is_empty() else "REJECT"," frames=",rows.size()," metrics=",metrics," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func body_entered(body:Node)->void:
	if body==target:
		collisions.append({"physics_tick":Engine.get_physics_frames(),"target":target.target_id,"body":str(body.name),"actual_tire_pose":pose(actor),"actual_tire_velocity":vec(actor.linear_velocity),"actual_source":"RigidBody3D.body_entered"})
func projected_px(cam:Camera3D,body:Node3D)->float:
	var sz:=cam.get_viewport().get_visible_rect().size
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var valid:=0
	for child in body.get_children():
		if not child is CollisionShape3D or child.shape==null:continue
		var debug:Mesh=child.shape.get_debug_mesh()
		if debug==null:continue
		var bb:=debug.get_aabb()
		for i in 8:
			var p:Vector3=child.global_transform*bb.get_endpoint(i)
			if cam.is_position_behind(p) or -cam.to_local(p).z<=cam.near*1.03:return 0.
			var uv:=cam.unproject_position(p)
			if not uv.is_finite():return 0.
			lo=lo.min(uv);hi=hi.max(uv);valid+=1
	if valid==0 or sz.y<=0.:return 0.
	var clipped:=Rect2(lo,hi-lo).intersection(Rect2(Vector2.ZERO,sz))
	return clipped.size.y/sz.y*720.
func read_fragments(cam:Camera3D)->Array:
	var result:Array=[]
	for body in g.world.debris.get_children():
		if body is RigidBody3D and body.get_meta("regional_source","")==TARGET_ID and not fragment_refs.has(str(body.name)):
			fragment_refs[str(body.name)]=body
			panel_stats[str(body.name)]={"mass_kg":body.mass,"first_position":vec(body.global_position),"min_clearance_m":INF,"resident_below_terrain_frames":0,"unresident_below_terrain_frames":0,"max_displacement_m":0.,"visible_moving_frames":0,"max_projected_height_px":0.}
	for name in fragment_refs:
		var body:RigidBody3D=fragment_refs[name]
		if not is_instance_valid(body):continue
		var st:Dictionary=panel_stats[name];var p:=body.global_position
		var clear:float=p.y-g.world.surface_fx_height(p.x,p.z)
		var resident:bool=g.world.regional_stream.fine.has(g.world.regional_stream._key(p))
		st.min_clearance_m=minf(st.min_clearance_m,clear)
		var start:Vector3=Vector3(st.first_position[0],st.first_position[1],st.first_position[2])
		st.max_displacement_m=maxf(st.max_displacement_m,p.distance_to(start))
		if clear< -1.:
			if resident:st.resident_below_terrain_frames+=1
			else:st.unresident_below_terrain_frames+=1
		var px:=projected_px(cam,body)
		st.max_projected_height_px=maxf(st.max_projected_height_px,px)
		var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,p,1|2|4,[body.get_rid(),actor.get_rid()])
		var visible:=px>=6. and body.linear_velocity.length()>=2. and cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		if visible:st.visible_moving_frames+=1
		result.append({"id":name,"position":vec(p),"velocity":vec(body.linear_velocity),"clearance_m":clear,"resident":resident,"height_px":px,"visible_moving":visible})
	return result
func read_frame(i:int)->bool:
	var cam:Camera3D=g.camera;var spec:Dictionary=g.effective_spec();var p:=actor.global_position
	var fit:=Fit.projected(cam,p,actor.global_basis,float(spec.radius),float(spec.width))
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,p,1|2|4,[actor.get_rid()])
	var clear:=cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var chips:Array=[]
	for burst in get_nodes_in_group(ImpactSpectacle.GROUP):
		if burst is ImpactSpectacle and not burst.actual_chip_sprite.is_empty():chips.append(burst.actual_chip_sprite.duplicate(true))
	var r:Dictionary={"index":i,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"time_scale":Engine.time_scale,"camera_pose":pose(cam),"camera_fov":cam.fov,"observation":{"source_camera":"SKATE CAM" if g.camera.shot==DescentCamera.Shot.SKATE else "OTHER","position":vec(p),"velocity":vec(actor.linear_velocity),"speed_mps":actor.linear_velocity.length(),"spin":vec(actor.angular_velocity),"full":fit.full,"height_ratio":fit.bounds.size.y,"line_clear":clear,"camera_ground_clearance_m":cam.global_position.y-g.world.height(cam.global_position.x,cam.global_position.z),"target_broken":target.broken,"target_height_px":projected_px(cam,target) if not target.broken else 0.,"actual_fragments":read_fragments(cam),"actual_source_chip_atlas":chips,"score":g.stage_score,"hits":g.career_hits.hits.keys()},"lens_effects":LensObserver.read(cam,g.lens_fx,g.camera.lens.snapshot())}
	if not route_only:
		var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if not need(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"Actual source native 720p raster"):return false
		var fn:="frame_%04d.png"%i
		if not need(im.save_png(out.path_join(fn))==OK,"Actual raw save"):return false
		r.merge({"path":fn,"sha256":FileAccess.get_sha256(out.path_join(fn)),"actual_framebuffer":[1280,720],"draw_calls":draws,"primitives":primitives})
	rows.append(r);return true
func verify()->bool:
	if not need(rows.size()==N,"Actual complete 150-frame route"):return false
	var lo:int=rows[0].physics_tick;var hi:int=rows[-1].physics_tick
	var hit:Dictionary={};var release:Dictionary={};var finite:Dictionary={}
	for e in trace_rows():
		if e.event=="career_hit" and hit.is_empty():hit=e
		if e.event=="regional_prop_release" and e.data.target==TARGET_ID:release=e
		if e.event=="career_finite_prop_impact" and e.data.target==TARGET_ID:finite=e
	var actual_callback:=false
	for c in collisions:
		if c.physics_tick>=lo and c.physics_tick<=hi and not hit.is_empty() and abs(int(c.physics_tick)-int(hit.physics_tick))<=2:actual_callback=true
	var stable:=0;var whole:=0;var close:=0;var pre:=0;var fragments_visible:=0;var atlas:=0
	for row in rows:
		var o:Dictionary=row.observation
		if o.source_camera=="SKATE CAM" and o.camera_ground_clearance_m>.3 and is_equal_approx(row.time_scale,1.):stable+=1
		if o.full and o.line_clear:whole+=1
		if o.height_ratio>=.09 and o.height_ratio<=.85:close+=1
		if not o.target_broken and o.target_height_px>=12. and o.full:pre+=1
		var n:=0
		for f in o.actual_fragments:
			if f.visible_moving:n+=1
		if n>=3:fragments_visible+=1
		if not o.actual_source_chip_atlas.is_empty():atlas+=1
	var displaced:=0;var below:=0
	for st in panel_stats.values():
		if st.max_displacement_m>=.5:displaced+=1
		below+=int(st.resident_below_terrain_frames)+int(st.unresident_below_terrain_frames)
	var ok:=true
	var actual_target_hit:bool=not hit.is_empty() and hit.data.target==TARGET_ID and hit.data.speed_mps>=25. and hit.data.evidence_type=="approach_momentum" and hit.physics_tick>=lo and hit.physics_tick<=hi and actual_callback
	ok=need(actual_target_hit,"Actual named first source body_entered ≥90km/h; explicit approach-momentum ledger, NOT measured solver impulse") and ok
	if actual_target_hit:event={"seq":int(hit.seq),"physics_tick":int(hit.physics_tick),"name":"career_hit"}
	ok=need(not release.is_empty() and not finite.is_empty() and absf(float(release.data.authored_kg)-105.)<.1 and absf(float(release.data.released_kg)-105.)<.1 and int(release.data.pieces)==panel_stats.size() and float(finite.data.momentum_error_ns)<.02 and float(finite.data.post_translation_j)<=float(finite.data.initial_translation_j)+.01,"Actual source finite 105kg catalogue fragment mass, momentum, energy ledger") and ok
	ok=need(displaced>=3 and below==0 and fragments_visible>=8,"Real same-source moving catalogue fragments, no actual terrain fallthrough") and ok
	ok=need(stable>=145 and whole>=113 and close>=90 and pre>=3,"Actual public Skate whole tire plus visible preimpact target") and ok
	ok=need(route_only or (clock.complete(N) and atlas>0),"Native actual clock and source chip atlas evidence") and ok
	metrics={"actual_direct_callback":actual_callback,"actual_hit":hit,"actual_source_release":release,"actual_finite_mass_response":finite,"preimpact_target_frames":pre,"whole_tire_frames":whole,"close_tire_frames":close,"skate_stable_frames":stable,"actual_catalogue_displaced_fragments":displaced,"terrain_below_frames":below,"three_projected_moving_fragment_frames":fragments_visible,"source_atlas_frames":atlas}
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
		elif a.begins_with("--"):flags.append(a)
	if source!="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed" or tag!="v0.4.6-preview" or not candidate_review or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120 or route_only!=(DisplayServer.get_name()=="headless") or "--caldera-eroded" not in flags or "--caldera-expedition-targets" not in flags:quit(2);return
	if not route_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("contact_shadows",true,false);settings.set_value("reduce_motion",false,false);settings.set_value("outdoor_atmosphere",0,false);settings_values=settings.values.duplicate(true)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(6)
	var p:CareerProgress=g.career.progress;p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,5000,6000];p.mastery_stars=[3,3,3,3,3,3]
	if not need(g.career.read_only and g._career_set_stage(3,CareerProgress.Mode.MASTERY),"Actual eligible read-only Caldera stage"):finish(4);return
	g._select_tire(6);await ticks(6)
	if not need(g.state=="READY" and g.career.selected_id=="suv" and g.world.regional_profile is CalderaErodedRegion,"Actual eroded Caldera source SUV"):finish(4);return
	for t in g.world.targets.get_children():
		if t is DescentTarget and t.target_id==TARGET_ID:target=t;break
	if not need(is_instance_valid(target) and target.prop_catalog_id==CATALOG and absf(target.prop_mass-105.)<.1 and not target.broken and target.collision_layer==2 and target.light_body==null and target.moving_body==null,"Actual source generator existing static catalogue collider and 105kg pieces"):finish(4);return
	target_witness={"id":TARGET_ID,"catalog":CATALOG,"source_mass_kg":target.prop_mass,"source_piece_count":target.prop_pieces.size(),"actual_initial_pose":pose(target),"source_model":"RegionalTargetCatalog built actual source art"}
	var chosen:=Route.choose(g,target)
	if not need(not chosen.is_empty(),"Actual source swept first named 105kg catalogue equipment with resident collision-ground ray"):finish(4);return
	var original_pose:=pose(target)
	g.aim_slider.value=fposmod(float(chosen.heading)+90.,360.);g.power_slider.value=g.power_slider.max_value
	for i in 8:
		var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key)
	g.launch();actor=g.tire
	if not need(g.state=="RUNNING" and g.stage_score==0 and g.career_hits.hits.is_empty() and pose(target)==original_pose and g.camera.manual==DescentCamera.Shot.SKATE,"Actual legal launch zero points, named source target untouched and manual public Skate"):finish(4);return
	actor.body_entered.connect(body_entered)
	var pos:Vector3=chosen.start;var v:Vector3=chosen.tangent*SPEED;var basis:=Basis(Vector3.UP,-deg_to_rad(float(chosen.heading)));var spec:Dictionary=g.effective_spec()
	var spin:=basis.z*(-CareerLaunchProfile.launch_spin(SPEED,float(spec.radius)))
	actor.freeze=true;actor.global_transform=Transform3D(basis,pos);g.last_position=pos;g.last_x=pos.x;g.world.sync_region(pos,v)
	actor.freeze=false;actor.linear_velocity=v;actor.angular_velocity=spin;actor.sleeping=false
	initial={"pose":pose(actor),"velocity":vec(v),"spin":vec(spin),"actual_source_route":chosen,"no_camera_pose_write":true,"no_target_write":true}
	if not route_only:
		var sun:DirectionalLight3D
		for node in g.world.get_children():
			if node is DirectionalLight3D:sun=node;break
		if not need(is_instance_valid(sun),"Actual scene world direct sunlight"):finish(4);return
		actual_sun={"node":str(g.world.get_path_to(sun)),"direction":vec(sun.global_basis.z),"lux":sun.light_intensity_lux,"shadow_contact":sun.shadow_contact_shadows_allow,"angular_distance":sun.light_angular_distance}
		for layer in root.find_children("*","CanvasLayer",true,false):
			if not layer is CinematicLensFX:layer.visible=false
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
