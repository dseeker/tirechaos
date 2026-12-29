extends SceneTree
## Native-only paired review of exact same public Atlas route. Actual variable
## cadence from real frame_post_draw; no fixed-fps, physics or camera override.
## Images retained in memory during the shot, encoded afterwards. This is a
## review sample sequence, not a released 30fps marketing take.
const SITE:="SWISS-TARGET-7615"
const RELEASE:=Vector2(2457.99438476562,4752.4052734375)
const TARGET:=Vector2(2460.71069335938,4752.4072265625)
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const NATIVE_INTERVAL_USEC:=200000
const NATIVE_MAX_IMAGES:=36
var native_stage:Node3D
var native_output:=""
var native_capture:=false
var native_last_capture_usec:=0
var native_launch_usec:=0
var native_hit_usec:=0
var native_rows:Array[Dictionary]=[]
var native_images:Array[Image]=[]
var native_errors:Array[String]=[]
var requested_quality:=2
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func frames(n:int)->void:
	for i in n:await physics_frame
func press(g:Node,key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true;g._unhandled_input(e)
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(t:Transform3D)->Array:return [v3(t.origin),v3(t.basis.x),v3(t.basis.y),v3(t.basis.z)]
func take_frame(phase:String)->void:
	var began:=Time.get_ticks_usec()
	if native_rows.size()>=NATIVE_MAX_IMAGES:return
	if not is_instance_valid(native_stage):native_errors.append("missing actual native stage");return
	var g:=native_stage
	var cam:Camera3D=g.director
	if not is_instance_valid(cam) or root.get_camera_3d()!=cam or not cam.current:native_errors.append("drawn camera not actual Swiss director");return
	var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if draws<=0 or primitives<=0:native_errors.append("zero real draw calls or primitives");return
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720):native_errors.append("missing actual 1280x720 framebuffer");return
	var seq:ImpactCinematic=g.director.impact_cinematic
	var optics:Dictionary=LensObserver.read(cam,g.lens_fx,g.director.optic.snapshot())
	for key in LensObserver.EFFECTS:
		if not optics.has(key):native_errors.append("actual lens observer lacks "+key)
	var row:Dictionary={"index":native_rows.size(),"phase":phase,"drawn_usec":began,"after_launch_sec":float(began-native_launch_usec)/1000000. if native_launch_usec>0 else null,"after_hit_sec":float(began-native_hit_usec)/1000000. if native_hit_usec>0 else null,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"draw_calls":draws,"primitives":primitives,"camera_pose":pose(cam.global_transform),"camera_fov":cam.fov,"director":g.director.telemetry(),"tire_pose":pose(g.tire.global_transform),"tire_velocity":v3(g.tire.linear_velocity),"tire_framed":cam.is_position_in_frustum(g.tire.global_position),"target_framed":cam.is_position_in_frustum(seq.last_target) if seq.active and seq.paired else null,"actual_contact_id":seq.trigger_id if seq.active else "","time_scale":Engine.time_scale,"orbit_active":seq.active,"orbit_elapsed_real":seq.elapsed,"lens_effects":optics,"readback_usec":Time.get_ticks_usec()-began}
	native_rows.append(row);native_images.append(im);native_last_capture_usec=began
	print("NATIVE DRAW SAMPLE ",JSON.stringify({"index":row.index,"phase":phase,"drawn_usec":began,"process_frame":row.process_frame,"physics_tick":row.physics_tick,"draw_calls":draws,"primitives":primitives,"readback_usec":row.readback_usec,"orbit_elapsed_real":seq.elapsed,"camera_fov":cam.fov,"actual_focus":optics.get("depth_of_field",{}),"actual_sun":optics.get("sun_flare",{})}))
func on_native_draw()->void:
	if native_capture and Time.get_ticks_usec()-native_last_capture_usec>=NATIVE_INTERVAL_USEC:
		take_frame("orbit" if native_stage.director.impact_cinematic.active else "running")
func write_native(positive:bool,witness:Dictionary)->void:
	var links:=0
	var last_usec:=0
	var largest_gap:=0.
	var orbit_samples:=0
	var paired_samples:=0
	var selective_count:=0
	var first_orbit_elapsed:=INF
	var last_orbit_elapsed:=0.
	var first_after_hit:=INF
	var last_after_hit:=0.
	var seen_focal:Array[float]=[]
	var hashes:Dictionary={}
	for i in native_rows.size():
		var row:=native_rows[i]
		var path:="native_%03d.png"%i
		if native_images[i].save_png(native_output.path_join(path))!=OK:native_errors.append("PNG write failed "+path);continue
		var digest:=FileAccess.get_sha256(native_output.path_join(path))
		row["path"]=path;row["sha256"]=digest
		if hashes.has(digest):native_errors.append("same actual raster captured twice "+path)
		hashes[digest]=true;links+=1
		if row.phase!="ready":
			if last_usec>0:largest_gap=maxf(largest_gap,float(int(row.drawn_usec)-last_usec)/1000000.)
			last_usec=int(row.drawn_usec)
		if row.after_hit_sec!=null:
			first_after_hit=minf(first_after_hit,float(row.after_hit_sec));last_after_hit=maxf(last_after_hit,float(row.after_hit_sec))
		if row.orbit_active:
			first_orbit_elapsed=minf(first_orbit_elapsed,float(row.orbit_elapsed_real));last_orbit_elapsed=maxf(last_orbit_elapsed,float(row.orbit_elapsed_real))
			orbit_samples+=1
			if row.tire_framed and row.target_framed:paired_samples+=1
			var dof:Dictionary=row.lens_effects.get("depth_of_field",{})
			var actual:Variant=dof.get("value")
			if bool(dof.get("active",false)) and actual is Dictionary and actual.get("focal_mm") is float:
				selective_count+=1
				seen_focal.append(float(actual.focal_mm))
	check(links==native_rows.size() and links>=12 and largest_gap<=.85,"actual unique native draws at sustainable variable cadence")
	if positive:
		check(orbit_samples>=10 and float(paired_samples)/float(maxi(1,orbit_samples))>=.8 and selective_count>0 and first_orbit_elapsed<=.5 and last_orbit_elapsed>=3.3,"actual drawn paired orbit and physical selective focus evidence")
		check(witness.get("native_wall_seconds",0.)>=3.35 and witness.get("native_wall_seconds",0.)<=4.65,"actual native orbit duration includes readbacks; no fake fixed clock")
	else:check(orbit_samples==0 and last_after_hit>=3.8 and first_after_hit<=.6,"actual stock drawn frames span the same physical post-hit window without orbit")
	var aggregate:=LensObserver.aggregate(native_rows)
	for required in ["distortion","chromatic_aberration","film_noise"]:
		check(bool(aggregate.get(required,{}).get("active",false)),"actual requested native lens active: "+required)
	check(not native_rows.is_empty() and native_rows[0].phase=="ready" and native_rows.back().phase=="handoff","actual before and handoff native raster")
	check(native_errors.is_empty(),"no native capture errors")
	var doc:Dictionary={"schema":1,"review_only":true,"editorial_accepted":false,"promo_eligible":false,"raster_visibility_review_required":true,"sample_method":"actual variable-wall-clock post-draw; memory images, no fixed fps, no encoding during impact","audio":"Dummy; silent diagnostic frames","release_baseline":"a03888ca39db3a1d408dfcca55c02ece1f3dced8","review_runtime":"d82f016b9de4d5e1127008d3eede3cdbfd34ca6c","positive":positive,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"frame_size":[1280,720],"requested_quality":requested_quality,"settings_actual":root.get_node("PlayerSettings").values.duplicate(true),"viewport_actual":{"scale":root.scaling_3d_scale,"msaa":root.msaa_3d,"taa":root.use_taa,"screen_aa":root.screen_space_aa},"source_flags":Array(OS.get_cmdline_user_args()),"lens_effects":aggregate,"largest_running_gap_sec":largest_gap,"orbit_samples":orbit_samples,"pair_framed":paired_samples,"selective_samples":selective_count,"selective_focal_mm":seen_focal,"frames":native_rows,"actual_route":witness,"errors":native_errors,"checks":checks,"failures":bad,"native_technical_pass":bad==0}
	var f:=FileAccess.open(native_output.path_join("native-review.json"),FileAccess.WRITE)
	if f==null:check(false,"native manifest write");return
	f.store_string(JSON.stringify(doc));f.close()
	print("SWISS NATIVE SAMPLE ACTUAL ",JSON.stringify({"positive":positive,"rows":native_rows.size(),"orbit_frames":orbit_samples,"pair_framed":paired_samples,"selective_frames":selective_count,"selective_mm":seen_focal,"largest_gap_s":largest_gap,"wall_s":witness.get("native_wall_seconds"),"lens_effects":LensObserver.aggregate(native_rows),"failures":bad}))
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or RenderingServer.get_rendering_device()==null:quit(9);return
	for a in OS.get_cmdline_args():
		if a.begins_with("--fixed-fps") or a.begins_with("--write-movie"):quit(9);return
	for a in args:
		if a=="--swiss-native-ultra":requested_quality=3
		if a.begins_with("--swiss-native-review-out="):native_output=a.trim_prefix("--swiss-native-review-out=")
	if native_output.is_empty() or not DirAccess.dir_exists_absolute(native_output):quit(9);return
	if "--execute-swiss-native-impact-review-qa" not in args or "--swiss-survey-detail" not in args:quit(2);return
	var enabled:bool="--swiss-impact-orbit-review" in args and "--no-swiss-impact-orbit-review" not in args
	var comfort:bool="--swiss-impact-comfort-qa" in args
	var manual:bool="--swiss-impact-manual-qa" in args
	var manual_cancel:bool="--swiss-impact-cancel-qa" in args
	var navigation_cancel:bool="--swiss-impact-navigation-qa" in args
	if comfort or manual or manual_cancel or navigation_cancel:quit(2);return
	if not enabled and (manual_cancel or navigation_cancel):quit(2);return
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("reduce_motion",comfort,false)
	settings.set_value("lens_strength",1.0,false)
	settings.set_value("quality",requested_quality,false);settings.set_value("film_look",true,false);settings.set_value("contact_shadows",true,false)
	settings.set_value("outdoor_atmosphere",0,false)
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await frames(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	check(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"actual public exploration mode card")
	set_meta(FreeExplorePlacement.STAGE_META,4);nav.hub.cards[11].pressed.emit()
	var g:Node3D
	for i in 500:
		await process_frame
		var m:=current_scene
		if is_instance_valid(m) and m.has_method("explore_stage_index") and int(m.call("explore_stage_index"))==4 and m.get("state")=="READY" and is_instance_valid(m.get("exploration_panel")):g=m;break
	if g==null:check(false,"actual Swiss public READY");quit(3);return
	await frames(3)
	check(g.career.exploring() and g.career.read_only and g.world.survey_detail!=null,"real read-only full source 2m exploration")
	check(g.cinematic_review==enabled,"explicit positive/negative policy matches actual stage")
	check(g.targets.source_count==8977,"same actual stock source field, no catalog injection")
	var spec:Dictionary={}
	for list in g.targets.placements.values():
		for s in list:
			if s.id==SITE:spec=s;break
	check(not spec.is_empty() and spec.get("position",Vector2.INF).distance_to(TARGET)<.05,"same real registered stock target")
	if bad>0:quit(4);return
	var panel:FreeExplorePanel=g.exploration_panel
	panel.close()
	for i in 73:
		var angle:=wrapf(90.-g.heading,-180.,180.)
		if absf(angle)<.01:break
		press(g,KEY_D if angle>0. else KEY_A)
	check(absf(wrapf(g.heading-90.,-180.,180.))<.01,"actual public aim 90 degrees")
	panel.open();panel.tire_picker.select(CareerProgress.TIRE_IDS.find("heavy_truck"));panel.map.selected=RELEASE;panel._picked(RELEASE)
	if panel.confirm_button.disabled:check(false,"recorded release safe: "+panel.status.text);quit(5);return
	panel.confirm_button.pressed.emit()
	for i in 90:
		await physics_frame
		if not panel.busy:break
	check(not panel.visible and g.career.selected_id=="heavy_truck" and g.tire.freeze and Vector2(g.tire.position.x,g.tire.position.z).distance_to(RELEASE)<.05,"same actual Atlas-confirmed release, no body injection")
	var target:RigidBody3D=g.targets.live.get(SITE)
	check(is_instance_valid(target) and target.get_meta("target_id")==SITE and not target.get_meta("full_resort_gear",false),"same original generic real target")
	if bad>0:quit(6);return
	var initial_target:=target.global_position
	for i in 80:
		if absf(g.power-10.)<=.25:break
		press(g,KEY_W if g.power<10. else KEY_S)
	check(absf(g.power-10.)<=.25,"real launch power 10 m/s")
	if manual:
		press(g,KEY_C)
		check(g.director.manual_view==1 and g.director.formation_enabled,"actual manual Formation")
	native_stage=g
	await process_frame
	await RenderingServer.frame_post_draw
	take_frame("ready")
	# Durable actual READY diagnostic even if a later real renderer stalls.
	if not native_images.is_empty():
		if native_images[0].save_png(native_output.path_join("native_000.png"))!=OK:native_errors.append("early ready diagnostic write")
	native_launch_usec=Time.get_ticks_usec()
	native_capture=true
	RenderingServer.frame_post_draw.connect(on_native_draw)
	press(g,KEY_SPACE)
	check(g.state=="RUNNING" and not g.tire.freeze,"real public SPACE release")
	var hit:Dictionary={}
	var hit_pose:Dictionary={}
	var after_ticks:=0
	var orbit_seen:=false
	var cancel_seen:=false
	var orbit_complete:=false
	var min_factor:=1.0
	var max_angle:=0.
	var max_angle_step:=0.
	var max_relative_motion:=0.
	var previous_offset:=Vector3.ZERO
	var orbit_wall_start:=0
	var orbit_wall_seconds:=0.
	var start_offset:=Vector3.ZERO
	var paired:=0
	var pair_framed:=0
	var min_camera_clearance:=INF
	var clock_max:=0.
	var motion:=0.
	var peak:=0.
	for i in 1500:
		await physics_frame
		if is_instance_valid(target):
			motion=maxf(motion,target.global_position.distance_to(initial_target))
			peak=maxf(peak,target.linear_velocity.length())
		if g.ledger.hits.has(SITE):
			if hit.is_empty():
				hit=g.ledger.hits[SITE].duplicate(true)
				native_hit_usec=Time.get_ticks_usec()
				for row in g.score_events:
					if row.event=="physical_target_hit" and row.data.id==SITE:hit_pose=row.duplicate(true);break
			after_ticks+=1
		var seq:ImpactCinematic=g.director.impact_cinematic
		if not hit.is_empty() and seq.active:
			if not orbit_seen:
				start_offset=g.director.global_position-g.tire.global_position
				previous_offset=start_offset
				orbit_wall_start=Time.get_ticks_usec()
			orbit_seen=true
			clock_max=maxf(clock_max,seq.elapsed)
			min_factor=minf(min_factor,Engine.time_scale)
			var offset:Vector3=g.director.global_position-g.tire.global_position
			var a:=Vector2(start_offset.x,start_offset.z);var b:=Vector2(offset.x,offset.z)
			if a.length()>.1 and b.length()>.1:max_angle=maxf(max_angle,absf(a.angle_to(b)))
			var prior:=Vector2(previous_offset.x,previous_offset.z)
			if prior.length()>.1 and b.length()>.1:max_angle_step=maxf(max_angle_step,absf(prior.angle_to(b)))
			max_relative_motion=maxf(max_relative_motion,offset.distance_to(start_offset))
			previous_offset=offset
			min_camera_clearance=minf(min_camera_clearance,g.director.position.y-g.world.height(g.director.position.x,g.director.position.z))
			if seq.paired and seq.elapsed>.45 and seq.elapsed<2.8:
				paired+=1
				if g.director.is_position_in_frustum(g.tire.position) and g.director.is_position_in_frustum(seq.last_target):pair_framed+=1
			if (manual_cancel or navigation_cancel) and seq.elapsed>.65:
				if manual_cancel:press(g,KEY_C)
				else:g.prepare_navigation_departure(false)
				cancel_seen=not seq.active and not g.cinematic_owned and is_equal_approx(Engine.time_scale,1.0)
				check(cancel_seen,"actual manual/navigation immediately restores owned time")
				break
		elif orbit_seen and not seq.active:
			orbit_complete=absf(seq.elapsed-ImpactCinematic.DURATION)<.02
			orbit_wall_seconds=float(Time.get_ticks_usec()-orbit_wall_start)/1000000.0
			check(not g.cinematic_owned and is_equal_approx(Engine.time_scale,1.0),"actual orbit exits and restores time")
			break
		if not enabled or comfort or manual:
			if native_hit_usec>0 and Time.get_ticks_usec()-native_hit_usec>=4000000:break
		if g.state!="RUNNING":break
	check(not hit.is_empty() and float(hit.get("evidence_ns",0.0))>0. and not hit_pose.is_empty(),"same real primary manifold/accepted physical ledger")
	if not hit_pose.is_empty():check(int(hit_pose.data.base_points)==440,"same unchanged base440 for stock target")
	native_capture=false
	if RenderingServer.frame_post_draw.is_connected(on_native_draw):RenderingServer.frame_post_draw.disconnect(on_native_draw)
	var credit_count:=0;var from_events:=0
	for row in g.score_events:
		if row.event=="physical_target_hit":
			from_events+=int(row.data.base_points)
			if row.data.id==SITE:credit_count+=1
		elif row.event=="ledger_reward":from_events+=int(row.data.points)
	check(credit_count==1 and g.targets.struck.has(SITE) and from_events==g.stage_score,"single exact target credit and score conservation")
	check(motion>.02 and peak>.05,"actual target physically displaced")
	if enabled and not comfort and not manual:
		check(orbit_seen and min_factor<=.35,"accepted real hit owns actual slowed camera")
		if manual_cancel or navigation_cancel:
			check(cancel_seen,"explicit cancellation restored owned time")
		else:
			check(orbit_complete and max_angle>.8 and max_relative_motion>1.0 and max_angle_step<deg_to_rad(30.),"actual four-second moving/eased orbit, no static slowdown")
			if DisplayServer.get_name()!="headless":check(absf(orbit_wall_seconds-ImpactCinematic.DURATION)<.65,"actual native app wall-clock four-second impact, not headless estimate")
			await frames(2)
			check(g.state=="RUNNING" and g.director.view==EverestScaleDirector.View.SKATE and g.director.skate.active and g.director.is_position_in_frustum(g.tire.position) and is_equal_approx(Engine.time_scale,1.0),"actual default active Skate resumes framed after impact")
			check(min_camera_clearance>.35,"camera remains above actual terrain")
			check(paired>0 and float(pair_framed)/float(maxi(1,paired))>=.80,"actual contact pair retained during central orbit")
	else:
		check(not orbit_seen and not g.cinematic_owned and is_equal_approx(Engine.time_scale,1.0),"stock/negative/comfort/manual preserve ordinary time and no impact orbit")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	var witness:Dictionary={"after_hit_wall_seconds":float(Time.get_ticks_usec()-native_hit_usec)/1000000. if native_hit_usec>0 else 0.,"enabled":enabled,"comfort":comfort,"manual":manual,"manual_cancel":manual_cancel,"navigation_cancel":navigation_cancel,"id":SITE,"release":[RELEASE.x,RELEASE.y],"hit":hit,"first_hit":hit_pose,"credit_count":credit_count,"score":g.stage_score,"score_events_sum":from_events,"after_ticks":after_ticks,"orbit_seen":orbit_seen,"orbit_complete":orbit_complete,"cancel_seen":cancel_seen,"max_elapsed_real":clock_max,"min_time_factor":min_factor,"final_time_scale":Engine.time_scale,"relative_angle_rad":max_angle,"max_angle_step_rad":max_angle_step,"relative_motion_m":max_relative_motion,"native_wall_seconds":orbit_wall_seconds if DisplayServer.get_name()!="headless" else null,"min_camera_clearance_m":min_camera_clearance if is_finite(min_camera_clearance) else null,"pair_frames":paired,"pair_framed":pair_framed,"target_displacement_m":motion,"target_peak_speed_mps":peak,"state":g.state,"checks":checks,"failures":bad}
	await process_frame
	await RenderingServer.frame_post_draw
	take_frame("handoff")
	write_native(enabled,witness)
	print("SWISS IMPACT REVIEW ACTUAL ",JSON.stringify(witness))
	print("SWISS IMPACT REVIEW ",checks-bad,"/",checks," failures=",bad)
	quit(int(bad>0))
