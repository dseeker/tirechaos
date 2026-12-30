extends SceneTree
## Optional actual Swiss accepted-contact material presentation on public route
## (site7615), no post-
## placement transform/impulse/score injection. Separate bounded process
## per arm; no native visual or performance acceptance from this QA.
const SITE:="SWISS-TARGET-7615"
const RELEASE:=Vector2(2457.99438476562,4752.4052734375)
const TARGET:=Vector2(2460.71069335938,4752.4072265625)
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func frames(n:int)->void:
	for i in n:await physics_frame
func press(g:Node,key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true;g._unhandled_input(e)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-swiss-contact-fx-review-qa" not in args or "--swiss-survey-detail" not in args:quit(2);return
	var enabled:bool="--swiss-impact-orbit-review" in args and "--no-swiss-impact-orbit-review" not in args
	for arg in args:
		if arg=="--swiss-impact-expect=on":enabled=true
		elif arg=="--swiss-impact-expect=off":enabled=false
	check(ExperimentalFeatures.find(&"swiss_impact_orbit").support==ExperimentalFeatures.Support.FORWARD_PLUS and not ExperimentalFeatures.find(&"swiss_impact_orbit").default_on,"actual registered native-only default OFF")
	check(ExperimentalFeatures.runtime_requested(&"swiss_impact_orbit")==enabled and ExperimentalFeatures.unavailable_reason(&"swiss_impact_orbit").is_empty(),"actual startup-latched feature expectation")
	var expect_fx:bool="--swiss-contact-fx-expect=on" in args
	if not expect_fx and "--swiss-contact-fx-expect=off" not in args:quit(2);return
	var comfort:bool="--swiss-impact-comfort-qa" in args
	var manual:bool="--swiss-impact-manual-qa" in args
	var manual_cancel:bool="--swiss-impact-cancel-qa" in args
	var navigation_cancel:bool="--swiss-impact-navigation-qa" in args
	var lens_off:bool="--swiss-impact-lens-off-qa" in args
	if int(comfort)+int(manual)+int(manual_cancel)+int(navigation_cancel)+int(lens_off)>1:quit(2);return
	if not enabled and (manual_cancel or navigation_cancel or lens_off):quit(2);return
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("reduce_motion",comfort,false)
	settings.set_value("lens_strength",0.0 if lens_off else 1.0,false)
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
	check(g.swiss_contact_fx_enabled==expect_fx,"actual independently gated Swiss contact FX policy")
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
	var optical_frames:=0
	var max_optical_mm:=0.0
	var min_optical_aperture:=INF
	var max_optical_ev_error:=0.0
	var optical_exact:=true
	for i in 1500:
		await physics_frame
		if is_instance_valid(target):
			motion=maxf(motion,target.global_position.distance_to(initial_target))
			peak=maxf(peak,target.linear_velocity.length())
		if g.ledger.hits.has(SITE):
			if hit.is_empty():
				hit=g.ledger.hits[SITE].duplicate(true)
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
			var optical:Dictionary=g.director.optic.snapshot()
			var actual:CameraAttributesPhysical=g.director.attributes as CameraAttributesPhysical
			if is_instance_valid(actual) and optical.profile=="EVEREST_MOVING_IMPACT" and not bool(optical.deep):
				optical_frames+=1
				max_optical_mm=maxf(max_optical_mm,actual.frustum_focal_length)
				min_optical_aperture=minf(min_optical_aperture,actual.exposure_aperture)
				max_optical_ev_error=maxf(max_optical_ev_error,absf(float(optical.ev100)-float(optical.stage_ev100)))
				optical_exact=optical_exact and is_equal_approx(actual.frustum_focal_length,float(optical.focal_mm)) and is_equal_approx(actual.exposure_aperture,float(optical.aperture_f)) and is_equal_approx(actual.frustum_focus_distance,float(optical.focus_m)) and is_equal_approx(g.director.fov,actual.get_fov()) and actual.frustum_focus_distance>=.25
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
			if after_ticks>=90:break
		if g.state!="RUNNING":break
	check(not hit.is_empty() and float(hit.get("evidence_ns",0.0))>0. and not hit_pose.is_empty(),"same real primary manifold/accepted physical ledger")
	if not hit_pose.is_empty():check(int(hit_pose.data.base_points)==440,"same unchanged base440 for stock target")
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
			check(optical_frames>0 and optical_exact and max_optical_mm>=45.0 and max_optical_ev_error<.01,"actual physical impact focal length, eased focus and EV preserved")
			check(min_optical_aperture>=8.9 if lens_off else min_optical_aperture<=4.2,"actual lens strength OFF retains wide aperture setting" if lens_off else "actual selective aperture active in optical shot")
			var restored_lens:Dictionary=g.director.optic.snapshot()
			check(bool(restored_lens.deep) and float(restored_lens.target_focal_mm)<=28.0 and float(restored_lens.target_aperture_f)>=8.0,"actual wider deep-focus Skate targets resume")
			check(paired>0 and float(pair_framed)/float(maxi(1,paired))>=.80,"actual contact pair retained during central orbit")
	else:
		check(not orbit_seen and not g.cinematic_owned and is_equal_approx(Engine.time_scale,1.0) and optical_frames==0,"stock/negative/comfort/manual preserve ordinary time and no impact optics")
	var fx_events:Array[Dictionary]=[]
	for row in g.events:
		if row.event=="swiss_contact_fx":fx_events.append(row)
	check(fx_events.size()==int(expect_fx),"exact one real accepted-contact presentation only when enabled")
	var fx:Dictionary={}
	if expect_fx and fx_events.size()==1 and not hit_pose.is_empty() and not hit.is_empty():
		fx=fx_events[0].data
		check(fx.id==SITE and fx.source_category=="chalet_crate" and int(fx.material_kind)==0 and fx.position==hit_pose.data.point,"actual same source accepted wood target and point")
		check(absf(float(fx.impulse_ns)-float(hit.evidence_ns))<.001 and absf(float(fx.actual_incoming_speed_mps)-float(hit.speed_mps))<.001 and absf(float(fx.energy_j)-.5*float(hit.evidence_ns)*float(hit.speed_mps))<.01 and bool(fx.energy_is_visual_proxy_not_transfer),"actual solver impulse/speed and clearly labeled visual energy proxy")
		check(int(fx.dust)>0 and int(fx.chips)>0 and bool(fx.visual_only) and bool(fx.chip_visual_presentation.texture_only),"existing source textured profile used, no decorative polygon fallback")
		if DisplayServer.get_name()=="headless":
			check(not bool(fx.actual_native_spawn) and not fx.has("actual_bound_chip_mesh") and g.swiss_contact_fx_root==null,"actual headless plan only, no false visual spawn")
		else:
			var actual:Dictionary=fx.get("actual_bound_chip_mesh",{})
			check(bool(fx.actual_native_spawn) and bool(actual.get("texture_only",false)) and int(actual.get("actual_particle_count",0))>0,"actual native textured fine chips emitted")
			if MaterialShardFX.enabled():
				check(int(actual.get("medium_shards",{}).get("count",0))>0,"actual native real material-specific medium shard batch emitted")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	print("SWISS CONTACT FX REVIEW ACTUAL ",JSON.stringify({"enabled":enabled,"comfort":comfort,"manual":manual,"manual_cancel":manual_cancel,"navigation_cancel":navigation_cancel,"lens_off":lens_off,"id":SITE,"release":[RELEASE.x,RELEASE.y],"hit":hit,"first_hit":hit_pose,"credit_count":credit_count,"score":g.stage_score,"score_events_sum":from_events,"after_ticks":after_ticks,"orbit_seen":orbit_seen,"orbit_complete":orbit_complete,"cancel_seen":cancel_seen,"max_elapsed_real":clock_max,"min_time_factor":min_factor,"final_time_scale":Engine.time_scale,"relative_angle_rad":max_angle,"max_angle_step_rad":max_angle_step,"relative_motion_m":max_relative_motion,"native_wall_seconds":orbit_wall_seconds if DisplayServer.get_name()!="headless" else null,"min_camera_clearance_m":min_camera_clearance if is_finite(min_camera_clearance) else null,"pair_frames":paired,"pair_framed":pair_framed,"target_displacement_m":motion,"target_peak_speed_mps":peak,"actual_optical_frames":optical_frames,"max_actual_focal_mm":max_optical_mm,"min_actual_aperture_f":min_optical_aperture if is_finite(min_optical_aperture) else null,"max_actual_ev_error":max_optical_ev_error,"actual_optics_exact":optical_exact,"state":g.state,"contact_fx_expected":expect_fx,"contact_fx_effective":g.swiss_contact_fx_enabled,"actual_contact_fx_events":fx_events.size(),"actual_contact_fx":fx,"checks":checks,"failures":bad}))
	print("SWISS CONTACT FX REVIEW ",checks-bad,"/",checks," failures=",bad)
	quit(int(bad>0))
