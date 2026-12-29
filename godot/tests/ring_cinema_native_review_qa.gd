extends SceneTree
## Actual public Ring Toss launch and physical bore encirclement; fixed-step
## sparse native rendered stills, not wall-clock/FPS or accepted trailer.
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const RUNTIME_REVIEW:="ed484457e1531aee27405ac164d1a3cc57544338"
const RELEASE_BASE:="a03888ca39db3a1d408dfcca55c02ece1f3dced8"
var checks:=0
var bad:=0
var output:=""
var expected:=false
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func ticks(n:int)->void:
	for i in n:await physics_frame
func press(g:AdvancedTireTrials,key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true;g._unhandled_key_input(e)
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(t:Transform3D)->Array:return [v3(t.origin),v3(t.basis.x),v3(t.basis.y),v3(t.basis.z)]
func actual_bore(g:AdvancedTireTrials)->Dictionary:
	var count:=0;var minimum:=INF;var cap:=0.;var pole_cylinder:=0.
	if is_instance_valid(g.tire):
		for child in g.tire.get_children():
			if child is CollisionShape3D and child.shape is BoxShape3D and not child.disabled:
				count+=1
				var box:=child.shape as BoxShape3D
				minimum=minf(minimum,Vector2(child.position.x,child.position.z).length()-box.size.x*.5)
	for child in g.pole.get_children():
		if child is CollisionShape3D and child.shape is CylinderShape3D and not child.disabled:pole_cylinder=(child.shape as CylinderShape3D).radius
		if child is MeshInstance3D and child.mesh is SphereMesh:cap=maxf(cap,(child.mesh as SphereMesh).radius)
	var center:float=Vector2(g.tire.position.x-g.pole.position.x,g.tire.position.z-g.pole.position.z).length() if is_instance_valid(g.tire) else -1.
	return {"actual_open_wall_boxes":count,"actual_inner_radius":minimum if count>0 else 0.,"actual_pole_cylinder_radius":pole_cylinder,"actual_pole_visual_cap_radius":cap,"center_distance":center,"actual_radial_clearance":minimum-center-maxf(pole_cylinder,cap) if count>0 else 0.}
func actual_state(g:AdvancedTireTrials)->Dictionary:
	var b:=g.tire
	return {"tire":pose(b.global_transform) if is_instance_valid(b) else null,"velocity":v3(b.linear_velocity) if is_instance_valid(b) else null,"angular":v3(b.angular_velocity) if is_instance_valid(b) else null,"pole":pose(g.pole.global_transform),"hold":g.ring_hold,"state":g.state,"score":g.score,"elapsed":g.elapsed,"time_scale":Engine.time_scale}
func cycle(g:AdvancedTireTrials,wanted:int)->void:
	var before:=actual_state(g)
	press(g,KEY_C)
	check(g.camera_choice==wanted and g.drone_enabled==(wanted==1) and before==actual_state(g),"actual C changes only camera, not solver/score/time")
	check(g.status_label.text.ends_with(["SKATE CAM","FORMATION","CHASE"][wanted]),"actual same-input-frame camera HUD label")
func take(g:AdvancedTireTrials,label:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	var cam:=g.camera
	if not is_instance_valid(cam) or root.get_camera_3d()!=cam or not cam.current:
		check(false,"actual current camera "+label);return
	var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or draws<=0 or primitives<=0:
		check(false,"actual native drawn 720p frame "+label);return
	var opt:Dictionary=g.advanced_optics.snapshot(cam)
	var bound:=bool(opt.active)
	var physical:Dictionary=opt.physical if bound else {"deep":true,"profile":"released stock plain FOV"}
	var lens:=LensObserver.read(cam,g.lens_fx,physical)
	var file:="%02d-%s.png"%[rows.size(),label]
	if im.save_png(output.path_join(file))!=OK:
		check(false,"actual PNG save "+label);return
	var b:=g.tire
	var pole_center:=g.pole.global_position+Vector3.UP*.2
	var row:Dictionary={"index":rows.size(),"shot":label,"camera_type":["skate","formation-drone","manual-chase"][g.camera_choice] if g.state==AdvancedTireTrials.State.RUNNING else "ready-result-wide","camera_choice":g.camera_choice,"actual_hud_status":g.status_label.text,"actual_camera_pose":pose(cam.global_transform),"camera_fov":cam.fov,"current_state":g.state,"actual_camera_optics":opt,"lens_effects":lens,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"drawn_usec":Time.get_ticks_usec(),"draw_calls":draws,"primitives":primitives,"actual_state":actual_state(g),"actual_bore":actual_bore(g),"tire_framed":cam.is_position_in_frustum(b.global_position) if is_instance_valid(b) else null,"pole_framed":cam.is_position_in_frustum(pole_center),"flatness":absf(b.global_basis.y.dot(Vector3.UP)) if is_instance_valid(b) else null,"speed_mps":b.linear_velocity.length() if is_instance_valid(b) else null,"path":file,"sha256":FileAccess.get_sha256(output.path_join(file))}
	if g.state==AdvancedTireTrials.State.RUNNING:
		# Read-only actual geometry policy at the already-drawn camera pose.
		row["read_only_plan"]=g.advanced_optics.plan(cam,g.camera_choice,b,g._trial_radius(),g._trial_width(),g.pole,g.checkpoints,g.checkpoint_half_widths,g.next_checkpoint,g.goal,g.course_width*.44,1.0) if expected else {}
		check(row.actual_hud_status.ends_with(["SKATE CAM","FORMATION","CHASE"][g.camera_choice]),"actual drawn HUD camera label "+label)
	rows.append(row)
	check(true,"actual native drawn still "+label)
	check(g.camera.attributes==null if not expected or g.state!=AdvancedTireTrials.State.RUNNING else ((not bound and g.camera.attributes==null) or (bound and g.camera.attributes==g.advanced_optics.physical)),"actual optical ownership "+label)
	if bound:
		check(bool(opt.authored_resource_unchanged) and absf(float(opt.physical.ev100)-float(opt.authored_ev))<.002 and row.tire_framed,"actual physical lens preserved exposure and visible tire "+label)
		if opt.plan.get("paired_required",false):check(opt.physical.deep and row.pole_framed,"actual paired target remains visible and deep focus "+label)
	if label=="chase-encircled":check(row.actual_bore.actual_open_wall_boxes==24 and row.actual_bore.actual_radial_clearance>0. and row.actual_state.hold>0. and row.flatness>.88 and row.speed_mps<.65 and row.pole_framed and row.tire_framed,"actual physical bore surrounds pole, both visible, natural settling")
	print("RING NATIVE DRAW ",JSON.stringify({"shot":label,"camera":row.camera_type,"bound":bound,"actual_camera_optics":opt,"physics_tick":row.physics_tick,"actual_bore":row.actual_bore,"hold":row.actual_state.hold}))
func launch_public(g:AdvancedTireTrials)->void:
	var h:=g.timing_hud as GolfTimingHUD
	check(is_instance_valid(h) and h.set_button.is_visible_in_tree() and not h.set_button.disabled and h.loft_input.is_visible_in_tree() and not g.launch_button.visible,"actual visible public TimingHUD and toss loft")
	if not is_instance_valid(h):return
	for i in 100:
		if absf(g.power-10.75)<.01:break
		press(g,KEY_W if g.power<10.75 else KEY_S)
	h.loft_input.value=55.
	check(absf(g.power-10.75)<.01 and absf(g.pitch-55.)<.01 and absf(h.power_value-10.75)<.01 and absf(g.aim)<.01 and absf(g.offset)<.01,"actual W/control sets 10.75m/s and 55 degree loft")
	h.set_button.pressed.emit()
func run()->void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or RenderingServer.get_rendering_device()==null:quit(8);return
	var args:=OS.get_cmdline_user_args()
	if "--execute-ring-native-optics-review" not in args:quit(2);return
	for a in args:
		if a.begins_with("--ring-native-review-out="):output=a.trim_prefix("--ring-native-review-out=")
		if a=="--ring-native-expect-optics":expected=true
	if output.is_empty() or not DirAccess.dir_exists_absolute(output):quit(2);return
	var settings:=root.get_node("PlayerSettings")
	check(ExperimentalFeatures.runtime_requested(&"ring_cinema_optics")==expected and not ExperimentalFeatures.runtime_requested(&"speed_cinema_optics") and not ExperimentalFeatures.runtime_requested(&"bowling_cinema_optics"),"actual independent startup policy")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("lens_strength",1.0,false);settings.set_value("film_look",true,false);settings.set_value("contact_shadows",false,false)
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:quit(3);return
	await scene_changed;await ticks(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	check(nav.hub.visible and nav.hub.cards[7].is_visible_in_tree(),"actual public Ring Hub card")
	nav.hub.cards[7].pressed.emit()
	var g:AdvancedTireTrials=null
	for i in 200:
		await process_frame
		if current_scene is AdvancedTireTrials and current_scene.scene_file_path=="res://scenes/ring_toss.tscn":g=current_scene as AdvancedTireTrials;break
	if g==null:quit(4);return
	await ticks(8)
	check(g.mode==AdvancedTireTrials.Mode.RING and g.state==AdvancedTireTrials.State.AIM and g.camera_choice==0 and g.camera.attributes==null and g.advanced_optics.configured==expected,"actual stock ready")
	await take(g,"ready")
	launch_public(g)
	check(g.state==AdvancedTireTrials.State.RUNNING and is_instance_valid(g.tire),"actual physical ring toss accepted")
	if g.state!=AdvancedTireTrials.State.RUNNING:quit(5);return
	check(actual_bore(g).actual_open_wall_boxes==24,"actual 24 convex wall shapes, open central bore")
	await ticks(8);await take(g,"skate")
	cycle(g,1);await ticks(8);await take(g,"formation")
	cycle(g,2);await take(g,"chase-approach")
	await ticks(48);await take(g,"chase-arc")
	await ticks(80);await take(g,"chase-descent")
	for i in 240:
		await physics_frame
		if g.state!=AdvancedTireTrials.State.RUNNING or g.ring_hold>.045:break
	check(g.state==AdvancedTireTrials.State.RUNNING and g.ring_hold>.045,"actual real centered ring-hold before result, no forced pole contact")
	await take(g,"chase-encircled")
	cycle(g,0);await ticks(4);await take(g,"skate-settle")
	for i in 1800:
		await physics_frame
		if g.state==AdvancedTireTrials.State.RESULT:break
	check(g.state==AdvancedTireTrials.State.RESULT and g.last_result.get("landed",false) and g.last_result.distance<.20 and g.last_result.combo==1 and g.last_result.points==100 and g.score==100,"actual complete physical pole encirclement and score100 once")
	await take(g,"result")
	check(g.camera.attributes==null and not g.advanced_optics.active and Engine.time_scale==1.0,"actual result restores ordinary camera and time")
	var active_modes:Dictionary={"skate":0,"formation-drone":0,"manual-chase":0}
	var paired:=0;var selective:=0;var actual_grade:=0
	for r in rows:
		if r.actual_camera_optics.active:
			if active_modes.has(r.camera_type):active_modes[r.camera_type]+=1
			paired+=int(r.actual_camera_optics.plan.get("paired_required",false) and r.actual_camera_optics.physical.deep and r.pole_framed)
		if r.lens_effects.get("depth_of_field",{}).get("active",false):selective+=1
		if r.lens_effects.get("film_noise",{}).get("active",false):actual_grade+=1
	check(rows.size()==9 and actual_grade>0,"actual native drawn scene and film source evidence")
	if expected:check(active_modes.skate>0 and active_modes["formation-drone"]>0 and active_modes["manual-chase"]>0 and paired>0,"actual all three native optical modes and paired deep view; fail closed if safe fit unavailable")
	else:check(active_modes.skate+active_modes["formation-drone"]+active_modes["manual-chase"]==0 and selective==0,"actual stock never binds optional lens")
	var d:Dictionary={"schema":1,"review_only":true,"editorial_accepted":false,"promo_eligible":false,"actual_app_wall_time_proven":false,"timing":"native fixed-step still diagnostic, not wall-time proof","runtime_review_source":RUNTIME_REVIEW,"published_baseline":RELEASE_BASE,"expected_optics":expected,"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"actual_settings":settings.values.duplicate(true),"frame_size":[1280,720],"actual_result":g.last_result.duplicate(true),"actual_final_bore":actual_bore(g),"active_modes":active_modes,"paired_deep_samples":paired,"selective_samples":selective,"film_shader_samples":actual_grade,"lens_effects":LensObserver.aggregate(rows),"frames":rows,"checks":checks,"failures":bad,"native_technical_pass":bad==0}
	var f:=FileAccess.open(output.path_join("ring-native-review.json"),FileAccess.WRITE)
	if f==null:quit(7);return
	f.store_string(JSON.stringify(d));f.close()
	print("RING NATIVE REVIEW ",JSON.stringify({"expected":expected,"active_modes":active_modes,"paired_deep_samples":paired,"selective_samples":selective,"actual_result":g.last_result,"checks":checks,"failures":bad}))
	quit(int(bad>0))
