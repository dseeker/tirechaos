extends SceneTree
## Actual native rendered diagnostics for optional Bowling rolling camera.
## Public existing controls, real Jolt contact, no physics/camera injection.
## Sparse artistic fixed-step stills are NOT wall-clock or hardware-FPS proof.
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const RUNTIME_REVIEW:="ed484457e1531aee27405ac164d1a3cc57544338"
const RELEASE_BASE:="a03888ca39db3a1d408dfcca55c02ece1f3dced8"
var checks:=0
var bad:=0
var output:=""
var expected:=false
var rows:Array[Dictionary]=[]
var pin_start:Dictionary={}
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func ticks(n:int)->void:
	for i in n:await physics_frame
func press(g:TireTrials,key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true;g._unhandled_key_input(e)
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(t:Transform3D)->Array:return [v3(t.origin),v3(t.basis.x),v3(t.basis.y),v3(t.basis.z)]
func current_pins(g:TireTrials)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for p in g.pins:
		if not is_instance_valid(p):continue
		var point:Vector3=pin_start.get(str(p.name),p.global_position)
		result.append({"name":str(p.name),"transform":pose(p.global_transform),"velocity":v3(p.linear_velocity),"angular_velocity":v3(p.angular_velocity),"displacement_m":point.distance_to(p.global_position),"framed":g.camera.is_position_in_frustum(p.global_position),"visible":p.visible})
	return result
func max_motion(g:TireTrials)->float:
	var high:=0.
	for row in current_pins(g):high=maxf(high,float(row.displacement_m))
	return high
func take(g:TireTrials,label:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	var cam:=g.camera
	if not is_instance_valid(cam) or root.get_camera_3d()!=cam or not cam.current:
		check(false,"actual current camera "+label);return
	var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or draws<=0 or primitives<=0:
		check(false,"actual drawn native 720p frame "+label);return
	var opt:Dictionary=g.bowling_optics.snapshot(cam)
	var bound:=bool(opt.active)
	var physical:Dictionary=opt.physical if bound else {"deep":true,"profile":"released stock plain FOV"}
	var lens:=LensObserver.read(cam,g.lens_fx,physical)
	var file:="%02d-%s.png"%[rows.size(),label]
	if im.save_png(output.path_join(file))!=OK:
		check(false,"actual PNG save "+label);return
	var row:Dictionary={"index":rows.size(),"shot":label,"camera_type":["skate","formation-drone","manual-chase"][g.camera_choice] if g.state==TireTrials.State.ROLLING else "ready-result-wide","camera_choice":g.camera_choice,"actual_hud_status":g.status_label.text,"actual_camera_pose":pose(cam.global_transform),"camera_fov":cam.fov,"current_state":g.state,"actual_camera_optics":opt,"lens_effects":lens,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"drawn_usec":Time.get_ticks_usec(),"draw_calls":draws,"primitives":primitives,"actual_tire":pose(g.active_tire.global_transform) if is_instance_valid(g.active_tire) else null,"actual_tire_velocity":v3(g.active_tire.linear_velocity) if is_instance_valid(g.active_tire) else null,"tire_framed":cam.is_position_in_frustum(g.active_tire.global_position) if is_instance_valid(g.active_tire) else null,"actual_pins":current_pins(g),"maximum_pin_displacement_m":max_motion(g),"score":g.bowling_score,"unique_pin_scores":g.pin_scored.size(),"time_scale":Engine.time_scale,"path":file,"sha256":FileAccess.get_sha256(output.path_join(file))}
	rows.append(row)
	if g.state==TireTrials.State.ROLLING:check(g.status_label.text.ends_with(["SKATE CAM","FORMATION","CHASE"][g.camera_choice]),"actual HUD selected-camera readout "+label)
	check(true,"actual native drawn still "+label)
	check(not bool(lens.get("sun_flare",{}).get("active",false)) and not bool(lens.get("lens_dirt",{}).get("active",false)),"indoor source never falsely solar "+label)
	check(g.camera.attributes==null if not expected or g.state!=TireTrials.State.ROLLING else ((not bound and g.camera.attributes==null) or (bound and g.camera.attributes==g.bowling_optics.physical)),"actual optical ownership "+label)
	if label in ["chase-pin-motion","chase-scatter"]:
		var moving_framed:=0
		for pin in row.actual_pins:
			if pin.visible and pin.framed and pin.displacement_m>.07:moving_framed+=1
		check(moving_framed>0,"actual displaced pin remains on sensor "+label)
	if bound:
		check(bool(opt.authored_resource_unchanged) and absf(float(opt.physical.ev100)-float(opt.authored_ev))<.002 and row.tire_framed,"actual physical camera EV and tire framing "+label)
	print("BOWLING NATIVE DRAW ",JSON.stringify({"shot":label,"camera":row.camera_type,"bound":bound,"actual_camera_optics":opt,"lens_effects":lens,"physics_tick":row.physics_tick,"draw_calls":draws,"primitives":primitives,"max_pin_displacement_m":row.maximum_pin_displacement_m}))
func manual_launch(g:TireTrials)->void:
	var timing:=g.timing_hud as GolfTimingHUD
	check(is_instance_valid(timing) and timing.is_visible_in_tree() and timing.set_button.is_visible_in_tree() and not timing.set_button.disabled and not g.shot_button.visible,"actual public visible timing HUD")
	if not is_instance_valid(timing):return
	for i in 60:
		if absf(g.power-12.)<.01:break
		press(g,KEY_W if g.power<12. else KEY_S)
	check(absf(g.power-12.)<.01 and absf(timing.power_value-12.)<.01 and absf(g.aim)<.01 and absf(g.offset)<.01,"actual W keys set exact centered strike")
	timing.set_button.pressed.emit()
func run()->void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or RenderingServer.get_rendering_device()==null:quit(8);return
	var args:=OS.get_cmdline_user_args()
	if "--execute-bowling-native-optics-review" not in args:quit(2);return
	for a in args:
		if a.begins_with("--bowling-native-review-out="):output=a.trim_prefix("--bowling-native-review-out=")
		if a=="--bowling-native-expect-optics":expected=true
	if output.is_empty() or not DirAccess.dir_exists_absolute(output):quit(2);return
	var settings:=root.get_node("PlayerSettings")
	check(ExperimentalFeatures.runtime_requested(&"bowling_cinema_optics")==expected,"actual startup optical policy")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("lens_strength",1.0,false);settings.set_value("film_look",true,false);settings.set_value("contact_shadows",false,false)
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:quit(3);return
	await scene_changed;await ticks(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	check(nav.hub.visible and nav.hub.cards[2].is_visible_in_tree(),"actual Mode Hub visible Bowling card")
	nav.hub.cards[2].pressed.emit()
	var g:TireTrials
	for i in 200:
		await process_frame
		if current_scene is TireTrials and current_scene.scene_file_path=="res://scenes/tire_bowling.tscn":g=current_scene as TireTrials;break
	if g==null:quit(4);return
	await ticks(8)
	check(g.state==TireTrials.State.AIM and g.pins.size()==10 and g.camera_choice==0 and g.camera.attributes==null,"actual default stock ready")
	for pin in g.pins:pin_start[str(pin.name)]=pin.global_position
	await take(g,"ready")
	manual_launch(g)
	check(g.state==TireTrials.State.ROLLING,"actual public shot launched")
	await ticks(24);await take(g,"skate")
	press(g,KEY_C);check(g.camera_choice==1 and g.drone_enabled and g.status_label.text.ends_with("FORMATION"),"actual same-input-frame Formation C and HUD")
	await ticks(36);await take(g,"formation")
	press(g,KEY_C);check(g.camera_choice==2 and not g.drone_enabled and g.status_label.text.ends_with("CHASE"),"actual same-input-frame chase C and HUD")
	await ticks(52);await take(g,"chase-approach")
	# Detect actual physical pin motion, not a scripted contact or score.
	var contact_tick:=-1
	for i in 350:
		await physics_frame
		if max_motion(g)>.07:
			contact_tick=Engine.get_physics_frames();break
		if g.state!=TireTrials.State.ROLLING:break
	check(contact_tick>=0 and max_motion(g)>.07,"actual physical pin motion detected")
	await take(g,"chase-pin-motion")
	await ticks(18);await take(g,"chase-scatter")
	press(g,KEY_C);check(g.camera_choice==0 and g.status_label.text.ends_with("SKATE CAM"),"actual same-input-frame return to Skate and HUD")
	await ticks(12);await take(g,"skate-after-hit")
	press(g,KEY_L);await ticks(8);await process_frame
	check(not g.bowling_optics.active and g.camera.attributes==null,"actual L off restores stock optics")
	press(g,KEY_L)
	settings.set_value("reduce_motion",true,false);await ticks(8);await process_frame
	check(not g.bowling_optics.active and g.camera.attributes==null,"actual comfort restores stock optics")
	settings.set_value("reduce_motion",false,false)
	for i in 4200:
		await physics_frame
		if g.state==TireTrials.State.RESULT:break
	check(g.state==TireTrials.State.RESULT and g.last_result.pins==10 and g.last_result.strike and g.bowling_score==300 and g.pin_scored.size()==10,"actual same full physical strike")
	await take(g,"result")
	check(g.camera.attributes==null and not g.bowling_optics.active and Engine.time_scale==1.0,"actual result stock lens and ordinary time")
	var active_modes:Dictionary={"skate":0,"formation-drone":0,"manual-chase":0}
	var selective:=0
	var actual_grade:=0
	for r in rows:
		if r.actual_camera_optics.active and active_modes.has(r.camera_type):active_modes[r.camera_type]+=1
		if r.lens_effects.get("depth_of_field",{}).get("active",false):selective+=1
		if r.lens_effects.get("film_noise",{}).get("active",false):actual_grade+=1
	check(rows.size()==8 and actual_grade>0,"actual native drawn still coverage and real film shader readback")
	if expected:check(active_modes.skate>0 and active_modes["formation-drone"]>0 and active_modes["manual-chase"]>0 and selective>0,"actual active native physical lenses in three modes and selective focus")
	else:check(active_modes.skate+active_modes["formation-drone"]+active_modes["manual-chase"]==0 and selective==0,"actual stock never binds optional physical lens")
	var d:Dictionary={"schema":1,"review_only":true,"editorial_accepted":false,"promo_eligible":false,"actual_app_wall_time_proven":false,"timing":"native rendered artistic sampled still diagnostic; if fixed-step, never real-time proof","engine_args":Array(OS.get_cmdline_args()),"runtime_review_source":RUNTIME_REVIEW,"published_baseline":RELEASE_BASE,"expected_optics":expected,"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"actual_settings":settings.values.duplicate(true),"frame_size":[1280,720],"actual_contact_motion_tick":contact_tick,"actual_result":g.last_result.duplicate(true),"active_modes":active_modes,"selective_samples":selective,"film_shader_samples":actual_grade,"lens_effects":LensObserver.aggregate(rows),"frames":rows,"checks":checks,"failures":bad,"native_technical_pass":bad==0}
	var f:=FileAccess.open(output.path_join("bowling-native-review.json"),FileAccess.WRITE)
	if f==null:quit(7);return
	f.store_string(JSON.stringify(d));f.close()
	print("BOWLING NATIVE REVIEW ",JSON.stringify({"expected":expected,"active_modes":active_modes,"selective_samples":selective,"actual_grade":actual_grade,"actual_result":g.last_result,"checks":checks,"failures":bad}))
	quit(int(bad>0))
