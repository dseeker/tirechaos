extends SceneTree
## Actual public Hub -> Bowling -> one physical strike -> Curling -> Bowling.
## Source-only optional optics; no body/score/pose writes. Fresh QA profiles
## and fixed-FPS headless logic are never claimed as native raster proof.
const KEY:=&"bowling_cinema_optics"
var checks:=0
var bad:=0
var expected:=false
var optics_samples:Dictionary={"SKATE":0,"FORMATION":0,"CHASE":0,"SELECTIVE":0}
var policy_plans:Dictionary={"SKATE":0,"FORMATION":0,"CHASE":0,"SELECTIVE":0,"FALLBACK":0}
var policy_plan_sane:=true
var headless_unbound:=true
var max_tele_mm:=0.0
var min_tele_aperture:=9.0
var finite_physical:=true
var framing:=true
var ev_preserved:=true
var inactive_preserved:=true
var physical_rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func ticks(n:int)->void:
	for i in n:await physics_frame
func press(g:TireTrials,key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true
	g._unhandled_key_input(e)
func shot_state(g:TireTrials)->Dictionary:
	var rows:Array[Dictionary]=[]
	for p in g.pins:
		if is_instance_valid(p):rows.append({"name":str(p.name),"p":LabTrace.vec(p.position),"v":LabTrace.vec(p.linear_velocity),"w":LabTrace.vec(p.angular_velocity),"rotation":LabTrace.vec(p.rotation),"freeze":p.freeze})
	var b:=g.active_tire
	return {"tire":{"position":LabTrace.vec(b.position),"velocity":LabTrace.vec(b.linear_velocity),"rotation":LabTrace.vec(b.rotation),"angular":LabTrace.vec(b.angular_velocity)} if is_instance_valid(b) else {},"pins":rows,"score":g.bowling_score,"unique_hits":g.pin_scored.size(),"state":g.state,"shot":g.shot}
func cycle(g:TireTrials,next:int)->void:
	var before:=shot_state(g)
	var scale:=Engine.time_scale
	press(g,KEY_C)
	check(g.camera_choice==next and g.drone_enabled==(next==1) and before==shot_state(g) and Engine.time_scale==scale,"actual C choice "+str(next)+" does not alter physics, score or time")
func observe(g:TireTrials)->void:
	var row:=g.bowling_optics.snapshot(g.camera)
	if DisplayServer.get_name()=="headless":
		# Released headless intentionally has no actual lens overlay. Never
		# enable the runtime path artificially. Read-only geometry decision
		# uses the same planner as real native, but is not active lens evidence.
		headless_unbound=headless_unbound and g.lens_fx==null and not row.active and g.camera.attributes==null and not g._bowling_optics_allowed()
		if expected:
			var p:=g.bowling_optics.plan(g.camera,g.camera_choice,g.active_tire,g.selected_radius(),g.selected_width(),g.pins,g.camera_choice==2 and g.active_tire.position.x>5.,1.0)
			if not p.safe:policy_plans.FALLBACK+=1
			else:
				policy_plan_sane=policy_plan_sane and is_finite(float(p.target_mm)) and p.target_mm<=p.cap_mm and p.depth_m>0. and p.subject_count>=1
				if "SKATE" in str(p.label):policy_plans.SKATE+=1
				elif "FORMATION" in str(p.label):policy_plans.FORMATION+=1
				elif "CHASE" in str(p.label):
					policy_plans.CHASE+=1
					if not p.deep and p.target_mm>=45. and p.aperture_f<=4.2:policy_plans.SELECTIVE+=1
		return
	if not row.active:
		inactive_preserved=inactive_preserved and g.camera.attributes==null
		return
	if not expected:inactive_preserved=false
	var phys:=g.camera.attributes as CameraAttributesPhysical
	if not is_instance_valid(phys):finite_physical=false;return
	var p:Dictionary=row.physical
	finite_physical=finite_physical and is_finite(phys.frustum_focal_length) and is_finite(phys.frustum_focus_distance) and phys.frustum_focus_distance>0. and absf(phys.frustum_focal_length-float(p.focal_mm))<.002 and absf(g.camera.fov-float(p.fov))<.01 and phys.frustum_focal_length<=float(row.frame_cap_mm)+.002
	ev_preserved=ev_preserved and row.authored_resource_unchanged and absf(float(p.ev100)-float(row.authored_ev))<.002 and phys!=g.trial_exposure
	framing=framing and g.camera.is_position_in_frustum(g.active_tire.global_position)
	if "SKATE" in str(row.profile):
		optics_samples.SKATE+=1
		finite_physical=finite_physical and p.deep and absf(phys.frustum_focal_length-18.0)<.01
	elif "FORMATION" in str(row.profile):
		optics_samples.FORMATION+=1
		finite_physical=finite_physical and p.deep
	elif "CHASE" in str(row.profile):
		optics_samples.CHASE+=1
		if not p.deep and phys.frustum_focal_length>=45. and phys.exposure_aperture<=4.2:
			optics_samples.SELECTIVE+=1
			max_tele_mm=maxf(max_tele_mm,phys.frustum_focal_length)
			min_tele_aperture=minf(min_tele_aperture,phys.exposure_aperture)
func segment(g:TireTrials,n:int,track_rows:=true)->void:
	for i in n:
		await physics_frame
		if g.state==TireTrials.State.ROLLING:observe(g)
		if track_rows and i%6==0:physical_rows.append(shot_state(g))
func open_card(index:int,path:String)->TireTrials:
	var nav:=root.get_node("ModeNavigation")
	nav.open_modes();await process_frame
	check(nav.hub.visible and nav.hub.cards[index].is_visible_in_tree(),"actual public visible mode card "+str(index))
	nav.hub.cards[index].pressed.emit()
	for i in 200:
		await process_frame
		if current_scene is TireTrials and current_scene.scene_file_path==path:return current_scene as TireTrials
	check(false,"public game mode loads "+path)
	return null
func public_launch(g:TireTrials,target:float)->void:
	# GolfTimingHUD is the actual visible manual-launch input; the legacy
	# hidden sliders/shot button are NOT pressed directly by this route.
	var timing:=g.timing_hud as GolfTimingHUD
	check(is_instance_valid(timing) and timing.is_visible_in_tree() and timing.set_button.is_visible_in_tree() and not timing.set_button.disabled and not g.shot_button.visible,"actual visible timing HUD manual launch control")
	if not is_instance_valid(timing):return
	for i in 60:
		if absf(g.power-target)<.01:break
		press(g,KEY_W if g.power<target else KEY_S)
	check(absf(g.power-target)<.01 and absf(timing.power_value-target)<.01 and absf(g.aim)<.01 and absf(g.offset)<.01,"actual public keys and timing HUD agree exact launch")
	timing.set_button.pressed.emit()
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-bowling-optics-qa" not in args:quit(2);return
	var pref:Variant=null
	for a in args:
		if a=="--bowling-optics-qa-expect=on":expected=true
		elif a=="--bowling-optics-qa-expect=off":expected=false
		elif a=="--bowling-optics-qa-write-saved=on":pref=true
		elif a=="--bowling-optics-qa-write-saved=off":pref=false
	var settings:=root.get_node("PlayerSettings")
	var policy:=ExperimentalFeatures.status(KEY,settings.experimental_values)
	check(policy.default_on==false and bool(policy.runtime_effective)==expected and settings.experimental_controls.has(String(KEY)),"actual startup-latched typed feature policy and UI")
	check(not ExperimentalFeatures.requested(KEY,PackedStringArray(["--bowling-cinema-optics","--no-bowling-cinema-optics"]),false),"explicit negative wins")
	check(not ExperimentalFeatures.requested(KEY,PackedStringArray(["--capture-mode"]),false),"capture baseline stays stock without explicit flag")
	if pref is bool:
		check(settings.set_experimental_value(String(KEY),pref),"actual public preference setter saves")
		check(settings.experimental_values[String(KEY)]==pref and settings.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile persisted preference")
		check(ExperimentalFeatures.runtime_requested(KEY)==expected,"saved toggle does not override latched current session")
		print("BOWLING OPTICS PREF ",JSON.stringify({"saved":pref,"policy":ExperimentalFeatures.status(KEY,settings.experimental_values),"checks":checks,"failures":bad}))
		quit(int(bad>0));return
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("lens_strength",1.0,false);settings.set_value("film_look",true,false)
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:quit(3);return
	await scene_changed;await ticks(2)
	var g:=await open_card(2,"res://scenes/tire_bowling.tscn")
	if g==null:quit(4);return
	await ticks(5)
	check(g.mode==TireTrials.Mode.BOWLING and g.state==TireTrials.State.AIM and g.pins.size()==10 and g.camera_choice==0 and g.camera.attributes==null and not g.bowling_optics.active,"real default Bowling ready, stock aiming geometry and C0")
	check(g.bowling_optics.configured==expected,"actual optional camera attribute adapter selection")
	var authored:=Vector4(g.trial_exposure.exposure_aperture,g.trial_exposure.exposure_shutter_speed,g.trial_exposure.exposure_sensitivity,g.trial_exposure.exposure_multiplier)
	public_launch(g,12.)
	check(g.state==TireTrials.State.ROLLING and is_instance_valid(g.active_tire),"actual controller accepted rolling launch")
	physical_rows.append(shot_state(g))
	await segment(g,24)
	cycle(g,1);await segment(g,36)
	cycle(g,2);await segment(g,90)
	# Existing L, comfort, tier and strength controls remain authoritative.
	press(g,KEY_L);await segment(g,6)
	check(not g.bowling_optics.active and g.camera.attributes==null,"actual L off restores identical ordinary camera optics")
	press(g,KEY_L);await segment(g,8)
	settings.set_value("reduce_motion",true,false);await segment(g,6)
	check(not g.bowling_optics.active and g.camera.attributes==null,"actual comfort setting removes optional camera optics")
	settings.set_value("reduce_motion",false,false)
	settings.set_value("quality",1,false);await segment(g,6)
	check(not g.bowling_optics.active and g.camera.attributes==null,"actual lower tier retains original lens")
	settings.set_value("quality",2,false)
	settings.set_value("lens_strength",0.0,false);await segment(g,6)
	check(not g.bowling_optics.active and g.camera.attributes==null,"actual zero lens strength retains original lens")
	settings.set_value("lens_strength",1.0,false)
	cycle(g,0);await segment(g,30)
	for i in 4200:
		if g.state==TireTrials.State.RESULT:break
		await physics_frame
		if g.state==TireTrials.State.ROLLING:observe(g)
		if i%12==0:physical_rows.append(shot_state(g))
	await ticks(3)
	check(g.state==TireTrials.State.RESULT and g.last_result.pins==10 and g.last_result.strike and g.bowling_score==300 and g.pin_scored.size()==10,"same physical ten-pin strike and score300 exactly once")
	check(not g.bowling_optics.active and g.camera.attributes==null,"result restores ordinary camera attributes")
	check(Vector4(g.trial_exposure.exposure_aperture,g.trial_exposure.exposure_shutter_speed,g.trial_exposure.exposure_sensitivity,g.trial_exposure.exposure_multiplier)==authored,"actual authored world exposure resource untouched")
	check(finite_physical and framing and ev_preserved and inactive_preserved,"actual safe finite focal/EV/frame guards and no feature when off")
	if DisplayServer.get_name()=="headless":
		check(headless_unbound and optics_samples.SKATE+optics_samples.FORMATION+optics_samples.CHASE+optics_samples.SELECTIVE==0,"headless actual optical overlay absent; no active camera attributes falsely claimed")
		if expected:check(policy_plan_sane and policy_plans.SKATE>0 and policy_plans.FORMATION>0 and policy_plans.CHASE>0 and policy_plans.SELECTIVE>=3,"read-only policy from actual camera geometry supports wide, formation and potential selective chase, not native activation")
	else:
		if expected:check(optics_samples.SKATE>0 and optics_samples.FORMATION>0 and optics_samples.CHASE>0 and optics_samples.SELECTIVE>=3,"actual native optics resources in all three manual modes, selective physical chase")
		else:check(optics_samples.SKATE+optics_samples.FORMATION+optics_samples.CHASE+optics_samples.SELECTIVE==0,"stock/negative session never binds optional lens")
	var result:=g.last_result.duplicate(true)
	var final_physical:=shot_state(g)
	var digest:=JSON.stringify(physical_rows).sha256_text()
	var curling:=await open_card(3,"res://scenes/tire_curling.tscn")
	if curling==null:quit(5);return
	await ticks(4)
	check(curling.mode==TireTrials.Mode.CURLING and not curling.bowling_optics.requested and not curling.bowling_optics.configured and curling.camera.attributes==null and curling.camera_choice==0,"actual Curling route untouched by Bowling-only switch")
	public_launch(curling,6.5);await ticks(12)
	check(curling.state==TireTrials.State.ROLLING and curling.camera.attributes==null,"actual Curling rolling view keeps original lens")
	var returning:=await open_card(2,"res://scenes/tire_bowling.tscn")
	if returning==null:quit(6);return
	await ticks(5)
	check(returning.camera_choice==0 and returning.state==TireTrials.State.AIM and returning.camera.attributes==null and not returning.bowling_optics.active and is_equal_approx(Engine.time_scale,1.0),"actual back-and-forward public route restores initial C0 and normal time")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	print("BOWLING OPTICS ACTUAL ",JSON.stringify({"expected":expected,"policy":policy,"actual_active_optics_samples":optics_samples,"headless_read_only_policy_plans":policy_plans,"headless_actual_overlay_unbound":headless_unbound,"max_tele_mm":max_tele_mm,"min_tele_aperture":min_tele_aperture,"final_result":result,"final_physical":final_physical,"actual_physical_rows":physical_rows.size(),"actual_physical_sha256":digest,"native_raster_proven":false,"checks":checks,"failures":bad}))
	print("BOWLING OPTICS QA ",checks-bad,"/",checks)
	quit(int(bad>0))
