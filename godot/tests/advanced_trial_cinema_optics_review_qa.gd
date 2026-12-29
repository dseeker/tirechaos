extends SceneTree
## Actual public Ring Toss or Speed Demon route; same existing C controls,
## actual solver, recorded real geometry and headless unbound optical policy.
## Native active lens/raster proof remains separate.
const KEYS:={"ring":&"ring_cinema_optics","speed":&"speed_cinema_optics"}
const PATHS:={"ring":"res://scenes/ring_toss.tscn","speed":"res://scenes/speed_demon.tscn"}
const CARDS:={"ring":7,"speed":10}
const LABELS=["SKATE CAM","FORMATION","CHASE"]
var checks:=0
var bad:=0
var mode_key:=""
var expected:=false
var plans:Dictionary={"SKATE":0,"FORMATION":0,"CHASE":0,"SELECTIVE":0,"PAIRED":0,"DEEP":0,"FALLBACK":0}
var active_optics:Dictionary={"SKATE":0,"FORMATION":0,"CHASE":0,"SELECTIVE":0}
var policy_sane:=true
var actual_unbound:=true
var native_sane:=true
var physical:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func ticks(n:int)->void:
	for i in n:await physics_frame
func press(g:AdvancedTireTrials,key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true;g._unhandled_key_input(e)
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func actual_state(g:AdvancedTireTrials)->Dictionary:
	var b:=g.tire
	return {"tire_position":v3(b.position),"velocity":v3(b.linear_velocity),"rotation":v3(b.rotation),"angular":v3(b.angular_velocity),"freeze":b.freeze,"pole":v3(g.pole.position) if is_instance_valid(g.pole) else null,"score":g.score,"combo":g.combo,"elapsed":g.elapsed,"checkpoint":g.next_checkpoint,"total_time":g.speed_total_time,"distance":g.course_distance,"state":g.state,"time_scale":Engine.time_scale}
func cycle(g:AdvancedTireTrials,next:int)->void:
	var before:=actual_state(g)
	press(g,KEY_C)
	check(g.camera_choice==next and g.drone_enabled==(next==1) and g.status_label.text.ends_with(LABELS[next]),"actual C"+str(next)+" and same-input-frame HUD")
	check(before==actual_state(g),"actual manual camera leaves body, moving target, scores and time unchanged")
func observe(g:AdvancedTireTrials)->void:
	var row:=g.advanced_optics.snapshot(g.camera)
	if DisplayServer.get_name()=="headless":
		# Do not fabricate a native overlay or force an active physical lens.
		actual_unbound=actual_unbound and g.lens_fx==null and not row.active and g.camera.attributes==null and not g._advanced_optics_allowed()
		if not expected:return
		var p:=g.advanced_optics.plan(g.camera,g.camera_choice,g.tire,g._trial_radius(),g._trial_width(),g.pole,g.checkpoints,g.checkpoint_half_widths,g.next_checkpoint,g.goal,g.course_width*.44,1.0)
		if p.get("paired_required",false):
			plans.PAIRED+=1
			policy_sane=policy_sane and p.get("subject_roles",[]).size()>1
			if mode_key=="ring":policy_sane=policy_sane and p.get("actual_pole_position")!=null
			else:policy_sane=policy_sane and int(p.get("registered_gate_index",-1))>=0
		if not p.safe:plans.FALLBACK+=1;return
		policy_sane=policy_sane and is_finite(float(p.target_mm)) and p.target_mm<=p.cap_mm and p.depth_m>0. and p.subject_count>=1
		if p.deep:plans.DEEP+=1
		if "SKATE" in str(p.label):plans.SKATE+=1
		elif "FORMATION" in str(p.label):plans.FORMATION+=1
		elif "CHASE" in str(p.label):plans.CHASE+=1
		if not p.deep and p.target_mm>=45. and p.aperture_f<=4.2:plans.SELECTIVE+=1
		# Ring keeps paired target deep; Speed never selectively zooms away
		# from course/checkpoint context.
		if mode_key=="speed":policy_sane=policy_sane and p.deep and p.target_mm<=32.
		elif bool(p.get("paired_required",false)):policy_sane=policy_sane and p.deep
		return
	if not row.active:
		native_sane=native_sane and g.camera.attributes==null
		return
	if not expected:native_sane=false;return
	var phys:=g.camera.attributes as CameraAttributesPhysical
	if not is_instance_valid(phys):native_sane=false;return
	var p:Dictionary=row.physical
	native_sane=native_sane and row.authored_resource_unchanged and phys!=g.trial_exposure and absf(float(p.ev100)-float(row.authored_ev))<.002 and absf(phys.frustum_focal_length-float(p.focal_mm))<.002 and absf(g.camera.fov-float(p.fov))<.01 and phys.frustum_focal_length<=float(row.frame_cap_mm)+.002 and g.camera.is_position_in_frustum(g.tire.global_position)
	if mode_key=="speed":native_sane=native_sane and p.deep and float(p.target_focal_mm)<=32.
	elif bool(row.get("plan",{}).get("paired_required",false)):native_sane=native_sane and p.deep
	if "SKATE" in str(row.profile):active_optics.SKATE+=1
	elif "FORMATION" in str(row.profile):active_optics.FORMATION+=1
	elif "CHASE" in str(row.profile):
		active_optics.CHASE+=1
		if not p.deep and phys.frustum_focal_length>=45. and phys.exposure_aperture<=4.2:active_optics.SELECTIVE+=1
func segment(g:AdvancedTireTrials,n:int,stride:int)->void:
	for i in n:
		await physics_frame
		if g.state!=AdvancedTireTrials.State.RUNNING:break
		observe(g)
		if i%stride==0:physical.append(actual_state(g))
func open_mode()->AdvancedTireTrials:
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	var index:int=CARDS[mode_key]
	check(nav.hub.visible and nav.hub.cards[index].is_visible_in_tree(),"actual public visible mode card")
	nav.hub.cards[index].pressed.emit()
	for i in 300:
		await process_frame
		if current_scene is AdvancedTireTrials and current_scene.scene_file_path==PATHS[mode_key]:return current_scene as AdvancedTireTrials
	check(false,"actual public trial loads")
	return null
func public_launch(g:AdvancedTireTrials,power_target:float)->void:
	var timing:=g.timing_hud as GolfTimingHUD
	check(is_instance_valid(timing) and timing.is_visible_in_tree() and timing.set_button.is_visible_in_tree() and not timing.set_button.disabled and not g.launch_button.visible,"actual visible timing HUD manual launch")
	if not is_instance_valid(timing):return
	for i in 100:
		if absf(g.power-power_target)<.01:break
		press(g,KEY_W if g.power<power_target else KEY_S)
	if mode_key=="ring":
		check(is_instance_valid(timing.loft_input) and timing.loft_input.is_visible_in_tree(),"actual visible ring loft input")
		if is_instance_valid(timing.loft_input):timing.loft_input.value=55.
		check(absf(g.pitch-55.)<.01,"actual visible ring loft control sets 55 degrees")
	check(absf(g.power-power_target)<.01 and absf(timing.power_value-power_target)<.01 and absf(g.aim)<.01 and absf(g.offset)<.01,"actual public keys and timing HUD agree exact physical launch")
	timing.set_button.pressed.emit()
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-advanced-optics-qa" not in args:quit(2);return
	var pref:Variant=null
	for a in args:
		if a.begins_with("--advanced-optics-qa-mode="):mode_key=a.trim_prefix("--advanced-optics-qa-mode=")
		elif a=="--advanced-optics-qa-expect=on":expected=true
		elif a=="--advanced-optics-qa-expect=off":expected=false
		elif a=="--advanced-optics-qa-write-saved=on":pref=true
		elif a=="--advanced-optics-qa-write-saved=off":pref=false
	if not KEYS.has(mode_key):quit(2);return
	var key:StringName=KEYS[mode_key]
	var other:StringName=KEYS["speed" if mode_key=="ring" else "ring"]
	var settings:=root.get_node("PlayerSettings")
	var policy:=ExperimentalFeatures.status(key,settings.experimental_values)
	check(policy.default_on==false and bool(policy.runtime_effective)==expected and settings.experimental_controls.has(String(key)),"actual startup-latched default OFF typed feature policy/UI")
	check(not ExperimentalFeatures.runtime_requested(other) and not ExperimentalFeatures.runtime_requested(&"bowling_cinema_optics"),"independent other trial optical preferences stay stock")
	var yes:="--"+mode_key+"-cinema-optics"
	var no:="--no-"+mode_key+"-cinema-optics"
	check(not ExperimentalFeatures.requested(key,PackedStringArray([yes,no]),false),"actual explicit negative wins")
	check(not ExperimentalFeatures.requested(key,PackedStringArray(["--capture-mode"]),false),"capture baseline does not implicitly opt in")
	if pref is bool:
		check(settings.set_experimental_value(String(key),pref),"actual public preference setter saves")
		check(settings.experimental_values[String(key)]==pref and settings.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile persisted preference")
		check(ExperimentalFeatures.runtime_requested(key)==expected and not ExperimentalFeatures.runtime_requested(other),"saved choice leaves current session and other feature unchanged")
		print("ADVANCED OPTICS PREF ",JSON.stringify({"mode":mode_key,"saved":pref,"policy":ExperimentalFeatures.status(key,settings.experimental_values),"checks":checks,"failures":bad}))
		quit(int(bad>0));return
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("lens_strength",1.0,false);settings.set_value("film_look",true,false)
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:quit(3);return
	await scene_changed;await ticks(2)
	var g:=await open_mode()
	if g==null:quit(4);return
	await ticks(5)
	check(g.state==AdvancedTireTrials.State.AIM and g.camera_choice==0 and g.camera.attributes==null and g.advanced_optics.configured==expected and not g.advanced_optics.active,"real default aim stock optics and expected optional configuration")
	var authored:=Vector4(g.trial_exposure.exposure_aperture,g.trial_exposure.exposure_shutter_speed,g.trial_exposure.exposure_sensitivity,g.trial_exposure.exposure_multiplier)
	var stride:=6 if mode_key=="ring" else 60
	public_launch(g,10.75 if mode_key=="ring" else 9.)
	check(g.state==AdvancedTireTrials.State.RUNNING and is_instance_valid(g.tire),"actual controller accepted physical launch")
	if g.state!=AdvancedTireTrials.State.RUNNING:quit(5);return
	physical.append(actual_state(g))
	await segment(g,8 if mode_key=="ring" else 60,stride)
	cycle(g,1);await segment(g,8 if mode_key=="ring" else 60,stride)
	cycle(g,2);await segment(g,100 if mode_key=="ring" else 240,stride)
	# Existing L/comfort/quality/zero-strength remain real on native.
	if g.state==AdvancedTireTrials.State.RUNNING:
		press(g,KEY_L);await segment(g,4,stride)
		check(not g.advanced_optics.active and g.camera.attributes==null,"actual L absence/disabled restores stock optics")
		press(g,KEY_L);settings.set_value("reduce_motion",true,false);await segment(g,4,stride)
		check(not g.advanced_optics.active and g.camera.attributes==null,"actual comfort retains stock lens")
		settings.set_value("reduce_motion",false,false);settings.set_value("quality",1,false);await segment(g,4,stride)
		check(not g.advanced_optics.active and g.camera.attributes==null,"actual low graphics tier retains stock lens")
		settings.set_value("quality",2,false);settings.set_value("lens_strength",0.0,false);await segment(g,4,stride)
		check(not g.advanced_optics.active and g.camera.attributes==null,"actual zero lens strength retains stock lens")
		settings.set_value("lens_strength",1.0,false)
		cycle(g,0);await segment(g,12 if mode_key=="ring" else 90,stride)
	for i in ceili(g.course_limit*120)+1200:
		if g.state!=AdvancedTireTrials.State.RUNNING:break
		await physics_frame
		if g.state==AdvancedTireTrials.State.RUNNING:observe(g)
		if i%stride==0:physical.append(actual_state(g))
	await ticks(3)
	check(g.state==AdvancedTireTrials.State.RESULT and g.last_result.success,"actual natural successful result")
	if mode_key=="ring":
		check(g.last_result.landed and g.last_result.distance<.20 and g.last_result.combo==1 and g.last_result.points==100,"actual airborne tire encircles real physical pole, no injected score")
	else:
		check(g.last_result.finished and g.last_result.checkpoints==g.last_result.required and g.last_result.required==14 and g.last_result.distance_m>=1200. and g.last_result.duration_s>=35.,"actual whole first long Speed course and all 14 ordered swept gates")
	check(not g.advanced_optics.active and g.camera.attributes==null and is_equal_approx(Engine.time_scale,1.0),"actual result restores ordinary lens and time")
	check(Vector4(g.trial_exposure.exposure_aperture,g.trial_exposure.exposure_shutter_speed,g.trial_exposure.exposure_sensitivity,g.trial_exposure.exposure_multiplier)==authored,"actual original world exposure unchanged")
	if DisplayServer.get_name()=="headless":
		check(actual_unbound and active_optics.SKATE+active_optics.FORMATION+active_optics.CHASE+active_optics.SELECTIVE==0,"actual headless has no bound optical attributes or overlay")
		if expected:check(policy_sane and plans.SKATE+plans.FORMATION+plans.CHASE>0 and plans.PAIRED>0 and plans.DEEP>0,"same runtime read-only planner sees real paired target/gate context; no native claim")
	else:
		check(native_sane,"actual native camera ownership/focal/EV/frame safety")
		if expected:check(active_optics.SKATE+active_optics.FORMATION+active_optics.CHASE>0,"actual native resource binds only when safe")
		else:check(active_optics.SKATE+active_optics.FORMATION+active_optics.CHASE==0,"actual stock/negative no native optical resource")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	print("ADVANCED OPTICS ACTUAL ",JSON.stringify({"mode":mode_key,"expected":expected,"policy":policy,"headless_read_only_plans":plans,"actual_active_optics_samples":active_optics,"headless_actual_overlay_unbound":actual_unbound,"actual_result":g.last_result,"final_physical":actual_state(g),"actual_physical_rows":physical.size(),"actual_physical_sha256":JSON.stringify(physical).sha256_text(),"native_raster_proven":false,"checks":checks,"failures":bad}))
	quit(int(bad>0))
