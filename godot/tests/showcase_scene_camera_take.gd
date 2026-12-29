extends SceneTree
## Actual released scenery camera route: independent natural launch per
## scene and camera. No staged physical pose, force, score or lens/light writes.
## Headless observation is a route proof only; native frames require actual review.
const Clock=preload("res://tests/showcase_capture_clock.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const REGIONS=["industrial","irish","highland","dolomites","caldera","swiss","everest"]
const FPS:=30
const N:=150
var region:=""
var camera_type:=""
var source:=""
var release_tag:=""
var out:=""
var trace_path:=""
var g:Node3D
var cam:Camera3D
var body:RigidBody3D
var fx:CinematicLensFX
var scene_path:=""
var world_profile:=""
var tire_id:=""
var seed_value:=0
var spec:Dictionary={}
var initial_pose:Array=[]
var initial_velocity:Array=[]
var initial_spin:Array=[]
var start_pose:Array=[]
var start_velocity:Array=[]
var start_path:=0.
var flags:Array=[]
var errors:Array[String]=[]
var rows:Array[Dictionary]=[]
var event:Dictionary={}
var route_only:=false
var clock:=Clock.new()
var original_render:=true
var settings_values:Dictionary={}
var requested_quality:=2
var request_film_look:=false
var request_contact_shadows:=false
var requested_atmosphere:=0
var require_sun:=false
var staged_vista:=false
var staged_witness:Dictionary={}
var solar_route:=false
var solar_witness:Dictionary={}
var solar_comparison:Dictionary={"status":"not_requested"}
var actual_quality:Dictionary={}
func _initialize()->void:call_deferred("run")
func require(ok:bool,msg:String)->bool:
	if not ok:errors.append(msg);printerr(msg)
	return ok
func vec(v:Vector3)->Array:return LabTrace.vec(v)
func pose(b:RigidBody3D)->Array:return [vec(b.global_position),vec(b.global_basis.x),vec(b.global_basis.y),vec(b.global_basis.z)]
func ticks(n:int)->void:
	for i in n:await physics_frame
func geography()->bool:return region in ["swiss","everest"]
func lab()->bool:return region=="industrial"
func key_c(n:int)->void:
	for i in n:
		var e:=InputEventKey.new();e.keycode=KEY_C;e.pressed=true
		if region=="everest":g.call("_input",e)
		elif lab():g.call("_unhandled_key_input",e)
		else:g.call("_unhandled_input",e)
func running()->bool:return bool(g.active) if lab() else str(g.state)=="RUNNING"
func path_m()->float:return float(g.path_m if lab() else (g.path_length if geography() else g.total_path))
func game_time()->float:return float(g.elapsed if lab() or geography() else g.time)
func score()->int:return int(g.score if lab() else g.stage_score)
func current_camera()->String:
	if lab():return "FORMATION DRONE" if g.camera.view==LabCamera.View.FORMATION else ("SKATE CAM" if g.camera.view==LabCamera.View.SKATE else ("OVERHEAD" if g.camera.view==LabCamera.View.OVERHEAD else "OTHER"))
	if geography():return str(g.director.telemetry().get("camera",""))
	return "FORMATION DRONE" if g.camera.shot==DescentCamera.Shot.FORMATION else ("SKATE CAM" if g.camera.shot==DescentCamera.Shot.SKATE else ("DRONE" if g.camera.shot==DescentCamera.Shot.DRONE else "OTHER"))
func height_at(p:Vector3)->float:
	return float(g.arena.surface_height(p.x,p.z)) if lab() else float(g.world.height(p.x,p.z))
func optics()->Dictionary:
	if geography():return g.director.optic.snapshot()
	if lab():return {}
	return g.camera.lens.snapshot()
func camera_selection_ok()->bool:
	var want:=camera_type=="formation-drone"
	if camera_type=="wide":
		if lab():return g.camera.view==LabCamera.View.OVERHEAD
		if geography():return g.director.manual_view==0
		return g.camera.manual==DescentCamera.Shot.DRONE
	if lab():return g.camera.view==(LabCamera.View.FORMATION if want else LabCamera.View.SKATE)
	if geography():return g.director.manual_view==(1 if want else 3)
	return g.camera.manual==(DescentCamera.Shot.FORMATION if want else DescentCamera.Shot.SKATE)
func solar_geometry()->Dictionary:
	var sun:DirectionalLight3D
	for child in g.world.get_children():
		if child is DirectionalLight3D:sun=child;break
	if not is_instance_valid(sun):return {"visible":false}
	var direction:=sun.global_basis.z.normalized()
	var uv:=CinematicLensFX.projected_sun(cam,direction)
	var sensor:=CinematicLensFX.on_sensor(uv)
	var clear:=false
	if sensor:
		var origin:=cam.global_position+direction*maxf(.08,cam.near)
		var ray:=PhysicsRayQueryParameters3D.create(origin,origin+direction*CinematicLensFX.SUN_QUERY_DISTANCE,0xffffffff)
		ray.collide_with_areas=false;ray.hit_from_inside=true
		clear=cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		var bounds:Array=g.world.call("physical_bounds") if g.world.has_method("physical_bounds") else []
		for dist:float in CinematicLensFX.TERRAIN_PROBE_DISTANCES:
			var p:=origin+direction*dist
			if bounds.size()==4 and (p.x<float(bounds[0]) or p.x>float(bounds[1]) or p.z<float(bounds[2]) or p.z>float(bounds[3])):continue
			if g.world.has_method("outside_map") and bool(g.world.call("outside_map",p)):continue
			if float(g.world.height(p.x,p.z))>p.y+1.5:clear=false;break
	return {"visible":sensor and clear,"on_sensor":sensor,"actual_sun_uv":[uv.x,uv.y],"direction":vec(direction),"solar_elevation_deg":rad_to_deg(asin(direction.y)),"lux":sun.light_intensity_lux,"direct_geometry_clear":clear,"native_runtime_probe":is_instance_valid(fx) and fx.sun_probe_count>0 and fx.sun_clear_fraction>0. and CinematicLensFX.on_sensor(fx.sun_uv)}
func setup()->bool:
	scene_path="res://scenes/tire_lab.tscn" if lab() else ("res://scenes/"+region+"_nextgen_stage.tscn" if geography() else "res://scenes/descent_next_gen.tscn")
	g=load(scene_path).instantiate();root.add_child(g);current_scene=g;await ticks(6)
	if lab():
		if not require(g.tire is RigidBody3D and g.full_course,"Actual released full tutorial course and rigid tire"):return false
		g.sliders["Launch speed (m/s)"].value=16.
		tire_id=str(TireSpec.SPECS[g.tire_index].get("name","actual starter lab tire"));seed_value=0;world_profile="full authored tutorial course"
		spec=TireSpec.SPECS[g.tire_index];cam=g.camera;key_c(3 if camera_type=="formation-drone" else (2 if camera_type=="wide" else 4));g.launch()
	elif geography():
		var p:=CareerProgress.new();var n:=4 if region=="swiss" else 5
		for i in n:
			p.clean_stars[i]=2;p.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
		p.selected_tire="suv" if n==4 else ("monster_truck" if staged_vista else "tractor")
		if staged_vista:
			p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,5000,6000];p.mastery_stars=[3,3,3,3,3,3]
			p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
		g.use_profile(p,CareerProgress.Mode.MASTERY if staged_vista else CareerProgress.Mode.CAREER,true);await ticks(6)
		if not require(g.state=="READY" and g.career.read_only and g.selected_tire_id==p.selected_tire,"Actual geographic read-only eligible tire setup"):return false
		if n==4:
			if not require(g.select_release(3),"Actual Swiss released ridge selection"):return false
			await ticks(3)
		tire_id=p.selected_tire;seed_value=62002;world_profile=g.world.get_script().resource_path;cam=g.director;key_c(1 if camera_type=="formation-drone" else (0 if camera_type=="wide" else 3))
		if not require(g.launch(8. if staged_vista else (14. if n==4 else 10.),270. if staged_vista else (225. if n==4 else 90.)),"Actual legal geographic launch"):return false
		spec=g.spec
		if staged_vista:
			# Separate disclosed staged shot candidate from immutable source DEM audit.
			# Only the tire initial state is staged; never move any target or camera.
			var pos:=Vector3(-100.,3716.4,-45.);var velocity:=Vector3(-35.,-15.,0.);var direction:=Vector3.LEFT
			var initial_clearance:=pos.y-float(g.world.height(pos.x,pos.z))-float(spec.radius)
			var projected:Array=[];var minimum:=INF
			for i in 7:
				var t:=float(i)*.5;var q:=pos+velocity*t+Vector3.DOWN*(.5*9.82*t*t)
				var clearance:=q.y-float(g.world.height(q.x,q.z))-float(spec.radius);minimum=minf(minimum,clearance);projected.append([t,clearance])
			if not require(initial_clearance>maxf(22.,float(spec.radius)*10.) and minimum>22. and velocity.length()>20. and velocity.y<-10. and g.stage_score==0 and g.hit_ids.is_empty(),"Actual DEM screened airborne initial route with no score or hit fabrication"):return false
			var basis:=Basis(direction,deg_to_rad(13.))*Basis(Vector3.UP,PI)
			var spin:=basis.z*(-CareerLaunchProfile.launch_spin(35.,float(spec.radius)))+direction*3.0+Vector3.UP*1.2
			var actor:RigidBody3D=g.tire;actor.freeze=true;actor.global_transform=Transform3D(basis,pos);g.last_position=pos
			g.world.request_chunks(pos,velocity);g.targets.sync(pos);g.director.start_measurement(actor)
			actor.freeze=false;actor.linear_velocity=velocity;actor.angular_velocity=spin;actor.sleeping=false
			staged_witness={"source_dem":"res://assets/elevation/everest/everest_dem_30m.tres","initial_clearance_m":initial_clearance,"projected_unvalidated_gravity_screen":projected,"actual_initial_position":vec(actor.global_position),"actual_initial_velocity":vec(actor.linear_velocity),"actual_initial_spin":vec(actor.angular_velocity),"scene_staged":true,"camera_written":false,"target_written":false,"ground_fidelity":"actual released immutable geographic DEM"}
	else:
		var index:=REGIONS.find(region)-1;var p:CareerProgress=g.career.progress
		p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,4500,5000];p.mastery_stars=[3,3,3,3,3,3]
		# QA read-only prior eligibility; no actual profile is persisted.
		if not require(g.career.read_only and g._career_set_stage(index,CareerProgress.Mode.MASTERY),"Read-only actual ordinary career stage"):return false
		g._select_tire(6);await ticks(6)
		if not require(g.biome==index and g.state=="READY" and g.career.selected_id=="suv" and is_instance_valid(g.world.regional_profile),"Actual released noncompact region and SUV"):return false
		tire_id=g.career.selected_id;seed_value=1234+index*71;world_profile=g.world.regional_profile.get_script().resource_path;cam=g.camera;key_c(2 if camera_type=="formation-drone" else (4 if camera_type=="wide" else 8))
		g.power_slider.value=g.power_slider.max_value
		if solar_route:g.aim_slider.value=260.
		g.launch();spec=g.effective_spec()
	body=g.tire;fx=g.lens_fx
	if not require(is_instance_valid(body) and running() and camera_selection_ok() and g.trace.file!=null,"Actual legal launch, exact public C camera, real trace"):return false
	initial_pose=pose(body);initial_velocity=vec(body.linear_velocity);initial_spin=vec(body.angular_velocity)
	# Acquisition is a natural ongoing run. No teleport, speed boost, target
	# movement or camera write. If a legal route stops before qualifying, red.
	for i in 120*FPS:
		await process_frame
		if not running():break
		if not is_instance_valid(body):break
		if (not staged_vista and path_m()<15.) or body.linear_velocity.length()<(20. if staged_vista else 8.):continue
		var fit:=Fit.projected(cam,body.global_position,body.global_basis,float(spec.radius),float(spec.width))
		if fit.full and fit.bounds.size.y>=(.018 if camera_type=="wide" else .08) and fit.bounds.size.y<=.84 and camera_selection_ok() and (camera_type!="wide" or not geography() or current_camera()=="CLIFF REVEAL"):
			if solar_route:
				var viewed:=solar_geometry()
				if not viewed.get("visible",false) or (not route_only and not viewed.get("native_runtime_probe",false)):continue
				solar_witness={"actual_initial_sun_geometry":viewed,"legal_aim_slider_deg":260.,"source_profile":"Released analytic atmosphere source set low solar elevation; not real-world weather","camera_written":false,"target_written":false}
			start_pose=pose(body);start_velocity=vec(body.linear_velocity);start_path=path_m();return true
	return require(false,"No actual mid-route visible moving subject opportunity; no staged replacement")
func snapshot()->Dictionary:
	return {"pose":pose(body),"velocity":vec(body.linear_velocity),"spin":vec(body.angular_velocity),"score":score(),"path":path_m(),"time":game_time(),"running":running()}
func trace_events()->Array[Dictionary]:
	var a:Array[Dictionary]=[]
	if FileAccess.file_exists(trace_path):
		for l in FileAccess.get_file_as_string(trace_path).split("\n",false):
			var e=JSON.parse_string(l)
			if e is Dictionary:a.append(e)
	return a
func save_report(code:int)->void:
	if is_instance_valid(g) and g.trace.file!=null:g.trace.close()
	var d:Dictionary={"format":1,"source_commit":source,"release_tag":release_tag,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"Ultra / native" if int(actual_quality.get("profile",2))==3 else "High / native","quality_actual":actual_quality,"requested_visual_settings":{"quality":requested_quality,"film_look":request_film_look,"contact_shadows":request_contact_shadows,"outdoor_atmosphere":requested_atmosphere},"lens_sun_required":require_sun,"settings":settings_values,"flags":flags,"scene":scene_path,"world":region,"actual_world_profile":world_profile,"actual_experimental_state":ExperimentalFeatures.snapshot(root.get_node("PlayerSettings").experimental_values),"actual_world_preview_flags":WorldPreviewProfile.selected(),"tire":tire_id,"camera":camera_type,"camera_type":camera_type,"wide_auto_vista":camera_type=="wide" and geography(),"lens_effects":LensObserver.aggregate(rows),"seed":seed_value,"staged":staged_vista,"staged_vista_witness":staged_witness,"solar_route":solar_route,"solar_route_witness":solar_witness,"solar_lens_comparison":solar_comparison,"initial_pose":initial_pose,"initial_velocity":initial_velocity,"initial_spin":initial_spin,"capture_start_pose":start_pose,"capture_start_velocity":start_velocity,"capture_start_path_m":start_path,"fps":FPS,"frame_size":[1280,720],"frames":rows,"event":event,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"expected_class":"everest-vista" if staged_vista else "scenery-motion","diagnostics":{"errors":errors,"headless_route_only":route_only,"actual_capture_clock":clock.snapshot() if not route_only else {}},"technical_gate_passed":code==0 and not route_only and errors.is_empty(),"editorial_accepted":false,"availability":"released"}
	var f:=FileAccess.open(out.path_join("route-proof.json" if route_only else "capture.json"),FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify(d,"\t")+"\n");f.close()
	else:errors.append("report write error")
	paused=false;clock.restore();RenderingServer.render_loop_enabled=original_render;Engine.time_scale=1.
	if is_instance_valid(g) and "career" in g and g.career!=null:g.career.cancel()
	print("SCENERY CAMERA ",region," ",camera_type," ", "PASS" if code==0 and errors.is_empty() else "REJECT"," headless=",route_only," frames=",rows.size()," event=",event," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func capture_row(i:int)->bool:
	if not require(running() and is_instance_valid(body) and camera_selection_ok(),"Natural run/camera ended or changed"):return false
	var fit:=Fit.projected(cam,body.global_position,body.global_basis,float(spec.radius),float(spec.width));var q:=PhysicsRayQueryParameters3D.create(cam.global_position,body.global_position,1|2|4,[body.get_rid()]);var clear:=body.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	var row:Dictionary={"index":i,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"time_scale":Engine.time_scale,"camera_pose":[vec(cam.global_position),vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)],"camera_fov":cam.fov,"observation":{"position":vec(body.global_position),"speed_mps":body.linear_velocity.length(),"velocity":vec(body.linear_velocity),"spin":vec(body.angular_velocity),"full_frame":fit.full,"height_ratio":fit.bounds.size.y,"line_clear":clear,"camera_actual":current_camera(),"camera_clearance_m":cam.global_position.y-height_at(cam.global_position),"actual_path_m":path_m(),"actual_score":score(),"actual_tire_clearance_m":body.global_position.y-height_at(body.global_position)-float(spec.radius)},"lens_effects":LensObserver.read(cam,fx,optics())}
	if solar_route:row.observation["solar_geometry"]=solar_geometry()
	if not route_only:
		var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if not require(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"Actual 720p native frame has draw counters"):return false
		var p:="frame_%04d.png"%i
		if not require(im.save_png(out.path_join(p))==OK,"Actual raw PNG write"):return false
		row["path"]=p;row["sha256"]=FileAccess.get_sha256(out.path_join(p));row["draw_calls"]=draws;row["primitives"]=primitives;row["actual_framebuffer"]=[im.get_width(),im.get_height()]
	rows.append(row);return true
func compare_solar_lens()->void:
	# Separate actual paused re-render via the released public L control.
	# Never alter, replace, synthesize or crop any of the 150 raw take frames.
	solar_comparison={"status":"unavailable","reason":"Last moving raw frame did not have actual active source flare+dirt","same_pose_required":true}
	if not solar_route or route_only or rows.size()!=N:return
	var on:Dictionary=rows.back()
	if not on.lens_effects.sun_flare.active or not on.lens_effects.lens_dirt.active:return
	var before:=snapshot();var before_cam:=[vec(cam.global_position),vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)]
	var before_fov:=cam.fov;var sun_before:=solar_geometry()
	paused=true
	var key:=InputEventKey.new();key.keycode=KEY_L;key.pressed=true
	g._unhandled_input(key)
	await process_frame;await RenderingServer.frame_post_draw
	var actual_after:=LensObserver.read(cam,fx,optics())
	var after_cam:=[vec(cam.global_position),vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)]
	var same:bool=snapshot()==before and before_cam==after_cam and is_equal_approx(before_fov,cam.fov)
	var off_ok:bool=not g.lens_effects_enabled and not fx.allowed and not actual_after.actual_overlay_visible and not actual_after.sun_flare.active and not actual_after.lens_dirt.active
	var image:=root.get_texture().get_image()
	var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var off_file:=out.path_join("lens-off-same-paused-source.png")
	if same and off_ok and is_instance_valid(image) and image.get_size()==Vector2i(1280,720) and draws>0 and primitives>0 and image.save_png(off_file)==OK:
		solar_comparison={"status":"actual_same_pose_source_toggle","on":{"path":on.path,"sha256":on.sha256,"lens_effects":on.lens_effects},"off":{"path":"lens-off-same-paused-source.png","sha256":FileAccess.get_sha256(off_file),"lens_effects":actual_after,"draw_calls":draws,"primitives":primitives},"before_camera":before_cam,"after_camera":after_cam,"before_fov":before_fov,"after_fov":cam.fov,"same_physical_snapshot":same,"source_solar_before":sun_before,"source_solar_after":solar_geometry(),"input":"Separate exact released public L input handler (paused editor QA)","caution":"Same paused bodies/camera/light; native temporal raster history can differ. This is a whole source optical overlay toggle, not isolated flare-only A/B.","editorial_accepted":false}
	else:solar_comparison={"status":"unavailable","reason":"Actual same pose/source L off and raw framebuffer gate not met","same_physical_snapshot":same,"actual_source_off":off_ok}
	# Restore exact existing setting through the same released L input, no
	# subsequent capture timeline mutation. This separate still is not a clip.
	if not g.lens_effects_enabled:g._unhandled_input(key)
	paused=false
func verify()->bool:
	if not require(rows.size()==N,"Actual 150-frame route required"):return false
	var full:=0;var close:=0;var safe:=0;var expected:=0;var uniq:Dictionary={}
	var wanted:="FORMATION DRONE" if camera_type=="formation-drone" else ("SKATE CAM" if camera_type=="skate" else ("CLIFF REVEAL" if geography() else ("OVERHEAD" if lab() else "DRONE")))
	for i in rows.size():
		var r:Dictionary=rows[i];var o:Dictionary=r.observation
		if i>0 and not require(r.process_frame==rows[i-1].process_frame+1 and r.physics_tick>rows[i-1].physics_tick,"Actual successive process and advancing physics IDs"):return false
		if o.full_frame and o.line_clear:full+=1
		if o.height_ratio>=(.018 if camera_type=="wide" else .08) and o.height_ratio<=.90:close+=1
		if o.camera_actual==wanted:expected+=1
		if o.camera_clearance_m>.3 and is_equal_approx(r.time_scale,1.):safe+=1
		if not route_only:uniq[r.sha256]=true
	require(path_m()-start_path>12.,"Actual substantial natural movement within the shot")
	require(expected>=(34 if camera_type=="wide" and geography() else 135),"Actual logical public camera mode throughout route (geographic automatic cliff reveal has source-limited hold)")
	for e in trace_events():
		if int(e.physics_tick)<int(rows.front().physics_tick) or int(e.physics_tick)>int(rows.back().physics_tick) or e.event!="sample":continue
		var d:Dictionary=e.get("data",{});var speed:=float(d.get("speed",0.))
		if d.has("velocity"):
			var v:Array=d.velocity;speed=Vector3(v[0],v[1],v[2]).length()
		if speed>=8. and (not staged_vista or (speed>=20. and str(d.get("director",{}).get("camera",""))=="CLIFF REVEAL" and float(d.get("director",{}).get("clearance_m",0.))>22.)):
			event={"seq":int(e.seq),"physics_tick":int(e.physics_tick),"name":"sample"};break
	require(not event.is_empty(),"Actual runtime movement sample in captured frame window")
	if staged_vista:
		var start_y:float=rows.front().observation.position[1];var min_y:=start_y;var air:=0
		for row in rows:
			min_y=minf(min_y,float(row.observation.position[1]))
			if row.observation.actual_tire_clearance_m>22. and row.observation.velocity[1]<-10.:air+=1
		staged_witness["actual_vertical_drop_m"]=start_y-min_y;staged_witness["actual_airborne_frames"]=air
		require(start_y-min_y>20. and air>=34,"Actual staged tire falls >20 m over measured terrain with real clear airborne frames")
	if solar_route:
		var clear_frames:=0
		for row in rows:
			if row.observation.solar_geometry.get("visible",false):clear_frames+=1
		solar_witness["actual_geometric_direct_sun_frames"]=clear_frames
		require(clear_frames>=20,"Actual source sun geometrically visible on sensor for >=20 actual moving frames")
	if not route_only:
		require(clock.complete(N) and uniq.size()>=147 and full>=113 and close>=90 and safe>=135 and expected>=(34 if camera_type=="wide" and geography() else 135),"Actual 5s native clock/no duplicate frames/whole subject/true selected camera gates")
		if camera_type=="wide":require(not LensObserver.aggregate(rows).depth_of_field.active,"Actual wide take remains deep focus rather than faked bokeh")
		var effects:=LensObserver.aggregate(rows)
		require(effects.film_noise.active,"Actual released native grade/grain shader branch bound/active")
		if camera_type=="skate":require(effects.distortion.active and effects.chromatic_aberration.active,"Actual Skate distortion/fringe uniforms active")
		if require_sun:require(effects.sun_flare.active and effects.lens_dirt.active,"Actual on-sensor source sun probe and native lens dirt uniforms active; visual acceptance separate")
		if solar_route:require(effects.sun_flare.active_frames>=20 and effects.lens_dirt.active_frames>=20,"At least 20 real native source sun/flare and dirt active frames, no post effect")
	return errors.is_empty()
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--showcase-region="):region=a.trim_prefix("--showcase-region=")
		elif a.begins_with("--showcase-camera="):camera_type=a.trim_prefix("--showcase-camera=")
		elif a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--capture-release-tag="):release_tag=a.trim_prefix("--capture-release-tag=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		elif a=="--showcase-headless-route-proof":route_only=true
		elif a.begins_with("--showcase-quality="):requested_quality=a.trim_prefix("--showcase-quality=").to_int()
		elif a=="--showcase-film-look":request_film_look=true
		elif a=="--showcase-contact-shadows":request_contact_shadows=true
		elif a.begins_with("--showcase-atmosphere="):requested_atmosphere=a.trim_prefix("--showcase-atmosphere=").to_int()
		elif a=="--showcase-require-sun":require_sun=true
		elif a=="--showcase-staged-vista":staged_vista=true
		elif a=="--showcase-solar-route":solar_route=true
		elif a.begins_with("--"):flags.append(a)
	if region not in REGIONS or camera_type not in ["formation-drone","skate","wide"] or requested_quality not in [2,3] or requested_atmosphere not in [0,1,2] or source.length()!=40 or release_tag.is_empty() or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or "--v04-world-preview" not in flags or "--baseline-world-preview" in flags or "--trace-stride=1" not in flags or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120:
		printerr("Exact source metadata, released world, real explicit scenery camera route required");quit(2);return
	if solar_route and (region!="irish" or camera_type!="skate" or requested_atmosphere!=1 or not require_sun or "--atmosphere-pilot-elevation=14" not in flags):printerr("Solar route requires explicit actual Ireland analytic sky and Skate");quit(2);return
	if staged_vista and (region!="everest" or camera_type!="wide"):printerr("Staged vista supports only exact Everest auto wide");quit(2);return
	if not lab() and not geography() and "--capture-mode" not in flags:printerr("Ordinary read-only career capture flag required");quit(2);return
	if route_only!=(DisplayServer.get_name()=="headless") or (not route_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan")):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",requested_quality,false);settings.set_value("reduce_motion",false,false);settings.set_value("film_look",request_film_look,false);settings.set_value("contact_shadows",request_contact_shadows,false);settings.set_value("outdoor_atmosphere",requested_atmosphere,false);settings_values=settings.values.duplicate()
	var ready:=await setup()
	if not ready:save_report(4);return
	actual_quality={"profile":int(settings.values.quality),"render_scale":root.scaling_3d_scale,"msaa_3d":int(root.msaa_3d),"taa":root.use_taa,"film_grade_requested":FilmLookPolicy.request("grade"),"film_focus_requested":FilmLookPolicy.request("focus")}
	if not route_only:
		# The Garage actively owns a separate showroom SubViewport directional
		# light even while gameplay is shown. Never select by arbitrary energy
		# across the entire scene tree. Prefer the actual runtime lens source;
		# fallback only to the same gameplay World3D's direct source light.
		var light_root:Node3D=g if lab() or geography() else g.world
		var sun:DirectionalLight3D
		var sun_source:="actual gameplay direct world light"
		if is_instance_valid(fx) and is_instance_valid(fx.sun_light) and fx.sun_light.get_world_3d()==cam.get_world_3d() and (fx.sun_light.get_parent()==light_root or lab()):
			sun=fx.sun_light;sun_source="actual gameplay runtime LensFX bound world light"
		else:
			for child in light_root.get_children():
				if child is DirectionalLight3D and child.get_world_3d()==cam.get_world_3d() and child.is_visible_in_tree():sun=child;break
		if lab() and sun==null:
			for child in g.find_children("*","DirectionalLight3D",true,false):
				if child.get_world_3d()==cam.get_world_3d() and child.is_visible_in_tree():sun=child;sun_source="actual Lab same gameplay world light";break
		var pilots:=light_root.find_children("OutdoorAtmospherePilot","",true,false)
		actual_quality["actual_sun"]={"node":str(light_root.get_path_to(sun)),"source_selection":sun_source,"same_gameplay_world":sun.get_world_3d()==cam.get_world_3d(),"lux":sun.light_intensity_lux,"shadow_enabled":sun.shadow_enabled,"contact_shadows":sun.shadow_contact_shadows_allow,"angular_distance":sun.light_angular_distance,"direction":vec(sun.global_basis.z)} if is_instance_valid(sun) else {}
		actual_quality["actual_surveyed_cinema_lighting"]=DesktopVisualQuality.surveyed_enabled() and is_instance_valid(sun) and sun.has_meta(DesktopVisualQuality.SURVEYED_META)
		actual_quality["actual_atmosphere_nodes"]=pilots.size()
		actual_quality["actual_atmosphere_node"]=not pilots.is_empty()
		actual_quality["actual_atmosphere_state"]=pilots[0].latest.duplicate(true) if not pilots.is_empty() else {}
		if geography() and "visual_material" in g.world and is_instance_valid(g.world.visual_material):actual_quality["actual_survey_sun_occlusion"]=g.world.visual_material.get_shader_parameter("survey_sun_occlusion")
		if not require(int(settings.values.quality)==requested_quality and bool(settings.values.film_look)==request_film_look and bool(settings.values.contact_shadows)==request_contact_shadows and int(settings.values.outdoor_atmosphere)==requested_atmosphere,"Actual requested scene native settings retained"):save_report(4);return
		if request_contact_shadows and not require(is_instance_valid(sun) and sun.shadow_contact_shadows_allow,"Actual native light contact-shadow setting enabled"):save_report(4);return
		if requested_atmosphere>0 and not require(not pilots.is_empty(),"Actual scene atmosphere node active, not only setting requested"):save_report(4);return
		for layer in root.find_children("*","CanvasLayer",true,false):
			if not layer is CinematicLensFX:layer.visible=false
		var before:=snapshot();paused=true;RenderingServer.render_loop_enabled=true
		if not require(clock.begin(),"Actual native fixed-step witness"):save_report(4);return
		for i in Clock.WARM_LIMIT:
			await process_frame;var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw;clock.complete_frame(witness,true)
			if clock.ready():break
		if not require(clock.ready() and snapshot()==before,"Actual native cadence and same physical state during paused preflight"):save_report(4);return
		paused=false
	for i in N:
		await process_frame
		if not route_only:
			var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw
			if not require(clock.complete_frame(witness,false),"Actual native postdraw cadence"):break
		if not capture_row(i):break
	if solar_route and not route_only and rows.size()==N:await compare_solar_lens()
	g.trace.close()
	var ok:=verify();save_report(0 if ok else 1)
