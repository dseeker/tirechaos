extends SceneTree
# Dormant native-only QA. Ordinary TireTrials scenes and public keyboard
# controls. No body/solver/score/camera pose writes. Real framebuffer only.
const Lane=preload("res://tests/trial_camera_visibility_fixture.gd")
var g:TireTrials
var cam:Camera3D
var settings:Node
var out:=""
var source:=""
var mode:=""
var arm:=""
var kind:=""
var actual_lane:CollisionShape3D
var actual_outer:CollisionShape3D
var actual_lips:Array[MeshInstance3D]=[]
var failed:=0
var checks:=0
var rows:Array[Dictionary]=[]
var frames:Array[Dictionary]=[]
var raw_file:FileAccess
var frame_file:FileAccess
var control_receipts:Dictionary={}
class AfterProcess extends Node:
	signal observed
	func _process(_dt:float)->void:observed.emit()
var observer:AfterProcess
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:failed+=1
	print(("PASS " if ok else "FAIL ")+label)
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed
		Input.parse_input_event(e);Input.flush_buffered_events()
func v(a:Vector3)->Array:return [a.x,a.y,a.z]
func rect(r:Rect2)->Array:return [r.position.x,r.position.y,r.size.x,r.size.y]
func hud()->Array:
	var out_rows:Array=[]
	for n in [g.round_label,g.score_label,g.side_label,g.status_label,g.hint_label,g.tire_choice_label,g.shot_button,g.power_slider,g.angle_slider,g.offset_slider,g.dock_panel]:
		if not is_instance_valid(n):continue
		out_rows.append({"name":str(n.name),"class":n.get_class(),"visible":n.is_visible_in_tree(),"rect":rect(n.get_global_rect()),"text":str(n.get("text")) if n is Label or n is Button else "","value":n.value if n is Range else 0.})
	return out_rows
func rb(b:RigidBody3D)->Dictionary:
	return {"name":str(b.name),"pos":v(b.global_position),"basis":[v(b.global_basis.x),v(b.global_basis.y),v(b.global_basis.z)],"vel":v(b.linear_velocity),"spin":v(b.angular_velocity),"sleeping":b.sleeping,"frozen":b.freeze,"visible":b.visible}
func source_geometry()->bool:
	for node in g.get_children():
		if node is StaticBody3D:
			for shape in node.get_children():
				if shape is CollisionShape3D and shape.shape is BoxShape3D:
					var dim:Vector3=shape.shape.size
					if dim.is_equal_approx(Vector3(36,.35,6)) and shape.global_position.is_equal_approx(Vector3(1,-.175,0)):actual_lane=shape
					elif dim.is_equal_approx(Vector3(44,.3,16)) and shape.global_position.is_equal_approx(Vector3(0,-.52,0)):actual_outer=shape
		elif node is MeshInstance3D and node.mesh is BoxMesh and node.mesh.size.is_equal_approx(Vector3(38,.1,.085)) and absf(absf(node.global_position.z)-3.02)<.0001 and absf(node.global_position.y-.04)<.0001:
			actual_lips.append(node)
	return is_instance_valid(actual_lane) and is_instance_valid(actual_outer) and actual_lips.size()==2
func actual_geometry()->Dictionary:
	var tire:=g.active_tire
	var actual_skate:=g.state==TireTrials.State.ROLLING and g.camera_choice==0 and not g.drone_enabled and is_instance_valid(tire)
	if not actual_skate:return {"actual_skate":false}
	var g0:=Lane.measure(cam,cam.global_position,tire,actual_lips)
	var size:=cam.get_viewport().get_visible_rect().size
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var near_min:=INF
	for p in Lane.cylinder_points(tire):
		var uv:=cam.unproject_position(p)/size
		lo=lo.min(uv);hi=hi.max(uv);near_min=minf(near_min,-cam.to_local(p).z-cam.near)
	var included:=near_min>.0 and Rect2(.02,.02,.96,.96).encloses(Rect2(lo,hi-lo))
	var sphere:=SphereShape3D.new();sphere.radius=SkateCameraRig.HANDHELD_SPHERE_M if SkateCameraRig.handheld_enabled() else .16
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=sphere;q.transform=Transform3D(Basis.IDENTITY,cam.global_position);q.collision_mask=7
	var clear:=cam.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
	var kind0:="none";var eye:=-1.
	for a in [actual_lane,actual_outer]:
		if Lane.inside_lane(a,cam.global_position):
			kind0="raised" if a==actual_lane else "outer"
			var box:=Lane.source_box(a)
			eye=cam.global_position.y-a.to_global(Vector3(0,box.size.y*.5,0)).y
			break
	return {"actual_skate":true,"external_los":g0,"full_projected_cylinder":included,"actual_near_margin":near_min,"actual_bounds":[lo.x,lo.y,hi.x,hi.y],"actual_camera_sphere_clear":clear,"actual_supported_ground":kind0,"actual_eye_height":eye,"actual_subject_lane":Lane.inside_lane(actual_lane,tire.global_position)}
func sample()->Dictionary:
	var tire:=g.active_tire
	var b:Array=[]
	for n in g.pins+g.stones:
		if is_instance_valid(n):b.append(rb(n))
	return {"tick":g.elapsed_ticks,"state":g.state,"shot":g.shot,"aim":g.aim,"power":g.power,"offset":g.offset,"camera_choice":g.camera_choice,"tire":rb(tire) if is_instance_valid(tire) else {},"bodies":b,"score":g.bowling_score,"curl_scores":g.curling_score.duplicate(),"result":g.last_result.duplicate(true),"pose":[v(cam.global_position),v(cam.global_basis.x),v(cam.global_basis.y),v(cam.global_basis.z)],"fov":cam.fov,"near":cam.near,"far":cam.far,"projection":str(cam.get_camera_projection()),"hud":hud(),"actual_rig":g.skate.snapshot(),"actual_geometry":actual_geometry(),"comfort":bool(settings.values.get("reduce_motion",false)),"lens_allowed":g.lens_fx.allowed}
func opaque_hud_regions()->Array:
	var out_rows:Array=[]
	var button:=g.shot_button
	if not button.is_visible_in_tree():return out_rows
	var style_name:StringName=[&"normal",&"pressed",&"hover",&"disabled",&"hover_pressed"][button.get_draw_mode()]
	var style:=button.get_theme_stylebox(style_name) as StyleBoxFlat
	if style!=null and style.bg_color.a>=.999 and style.draw_center:
		var margin:=maxi(maxi(style.corner_radius_top_left,style.corner_radius_top_right),maxi(style.corner_radius_bottom_left,style.corner_radius_bottom_right))+4
		var r:=button.get_global_rect().grow(-float(margin))
		if r.size.x>10. and r.size.y>10.:out_rows.append({"rect":rect(r),"control":"actual shot button","style":str(style_name),"alpha":style.bg_color.a})
	return out_rows
func capture(label:String)->void:
	var before:=sample()
	paused=true
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var p:=out.path_join(label+".png")
	ck(im!=null and not im.is_empty() and im.save_png(p)==OK,"actual native "+label+" framebuffer")
	var after:=sample()
	ck(before==after,"capture preserves exact ordinary actual state "+label)
	frames.append({"label":label,"row":before,"sha256":FileAccess.get_sha256(p),"size":[im.get_width(),im.get_height()],"viewport":rect(cam.get_viewport().get_visible_rect()),"opaque_hud_regions":opaque_hud_regions()})
	frame_file.store_line(JSON.stringify(frames.back()));frame_file.flush()
	RenderingServer.render_loop_enabled=false
	paused=false
func game_speed()->float:
	return g.active_tire.linear_velocity.length() if is_instance_valid(g.active_tire) else 0.
func check_declared_option(flag:StringName,flag_cli:String,flag_off:String,args:PackedStringArray,expected:bool)->void:
	ck(ExperimentalFeatures.runtime_requested(flag)==expected,"actual declared independent camera feature")
	ck(((flag_cli in args)==(arm!="stock")) and ((flag_off in args)==(arm=="negative")),"exact flag controls")
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):mode=a.trim_prefix("--scene=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--trial-camera-arm="):arm=a.trim_prefix("--trial-camera-arm=")
		if a.begins_with("--trial-camera-kind="):kind=a.trim_prefix("--trial-camera-kind=")
	if mode not in ["tire_bowling","tire_curling"] or kind not in ["lane","high-eye"] or arm not in ["stock","negative","positive"] or source.length()!=40 or out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	var args:=OS.get_cmdline_user_args()
	var expected:=arm=="positive"
	var flag:=&"trial_lane_skate_review" if kind=="lane" else &"skate_high_eye_feed_review"
	var flag_cli:="--trial-lane-skate-review" if kind=="lane" else "--skate-high-eye-feed-review"
	var flag_off:="--no-trial-lane-skate-review" if kind=="lane" else "--no-skate-high-eye-feed-review"
	check_declared_option(flag,flag_cli,flag_off,args,expected)
	ck(SkateCameraRig.handheld_enabled()==(kind=="high-eye"),"actual exact legacy lane or existing handheld mode scope")
	DirAccess.make_dir_recursive_absolute(out)
	raw_file=FileAccess.open(out.path_join("partial-raw.jsonl"),FileAccess.WRITE)
	frame_file=FileAccess.open(out.path_join("partial-frames.jsonl"),FileAccess.WRITE)
	if raw_file==null or frame_file==null:quit(3);return
	settings=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("lens_strength",1.,false);settings.set_value("reduce_motion",false,false)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/"+mode+".tscn").instantiate()
	root.add_child(g)
	observer=AfterProcess.new();observer.process_priority=100;root.add_child(observer)
	for i in 12:await observer.observed
	cam=g.camera
	ck(g.state==TireTrials.State.AIM and cam.attributes==null and cam.current and source_geometry(),"actual READY/current camera and actual exact source lane/outer/lip geometry")
	ck(not g.trace.path.is_empty() and g.trace.file!=null,"actual durable source route trace")
	await capture("00-ready")
	var target_power:=12. if mode=="tire_bowling" else 6.5
	for i in roundi((target_power-g.power_slider.value)/.25):key(KEY_W)
	control_receipts["keyboard_power"]=absf(g.power-target_power)<.001 and g.aim==0. and g.offset==0.
	ck(control_receipts.keyboard_power,"actual keyboard aim/power legal")
	key(KEY_SPACE)
	var last_tick:=-1
	var early_rows:=0
	var early_blocked:=0
	var early_unframed:=0
	var early_unsafe:=0
	var early_excess_steps:=0
	var early_emergency:=0
	var affected_feed:=0
	var supported_early:=0
	var captured:=false
	var comfort_seen:=false
	var restore_seen:=false
	for i in 5500:
		await observer.observed
		if g.state==TireTrials.State.AIM:continue
		var t:=g.elapsed_ticks
		if t==last_tick and g.state==TireTrials.State.ROLLING:continue
		var row:=sample()
		rows.append(row)
		raw_file.store_line(JSON.stringify(row))
		if t%30==0:raw_file.flush()
		if last_tick>=0 and g.state==TireTrials.State.ROLLING:ck(t==last_tick+1,"actual consecutive solver sample")
		last_tick=t
		var geo:Dictionary=row.actual_geometry
		var rig:Dictionary=row.actual_rig
		if geo.actual_skate and t<=155:
			early_rows+=1
			early_blocked+=int(not bool(geo.external_los.clear))
			early_unframed+=int(not bool(geo.full_projected_cylinder))
			early_unsafe+=int(not bool(geo.actual_camera_sphere_clear))
			early_emergency=maxi(early_emergency,int(rig.get("emergency_cuts",0)))
			var bound:=maxf(.14,(game_speed()+9.)/120.)+.16
			early_excess_steps+=int(float(rig.get("camera_step_m",0.))>bound)
			supported_early+=int(geo.actual_supported_ground=="raised")
			var settle:Dictionary=rig.get("high_eye_settle",{})
			if not settle.is_empty() and float(settle.original_feed_m)>float(settle.actual_feed_m):affected_feed+=1
		# All controls are exercised while genuinely ROLLING, before a
		# normal 12 m/s Bowling shot can reach the pin deck and settle.
		if g.state==TireTrials.State.ROLLING:
			if t==20:await capture("00a-initial-20t")
			if t==48:await capture("01-rolling")
			if t==96:await capture("02-rolling-later");captured=true
			if t==108:settings.set_value("reduce_motion",true,false)
			if t==120:
				comfort_seen=true
				control_receipts["comfort_on"]=row.comfort
				ck(control_receipts.comfort_on,"actual comfort setting active")
				await capture("03-comfort")
			if t==132:settings.set_value("reduce_motion",false,false)
			if t==144:
				restore_seen=true
				control_receipts["comfort_off"]=not row.comfort
				ck(control_receipts.comfort_off,"actual comfort restored")
				await capture("04-comfort-restored")
			if t==156:key(KEY_C)
			if t==164:
				control_receipts["formation"]=g.camera_choice==1 and g.drone_enabled
				ck(control_receipts.formation,"actual C formation")
			if t==168:key(KEY_C)
			if t==176:
				control_receipts["chase"]=g.camera_choice==2 and not g.drone_enabled
				ck(control_receipts.chase,"actual C chase")
			if t==180:key(KEY_C)
			if t==188:
				control_receipts["skate"]=g.camera_choice==0 and not g.drone_enabled
				ck(control_receipts.skate,"actual C Skate restored")
			if t==192:key(KEY_L)
			if t==204:
				control_receipts["lens_off"]=not row.lens_allowed
				ck(control_receipts.lens_off,"actual L clears lens policy")
			if t==216:key(KEY_L)
			if t==228:
				control_receipts["lens_on"]=row.lens_allowed
				ck(control_receipts.lens_on,"actual L restores lens policy")
		if g.state==TireTrials.State.RESULT:
			ck(cam.attributes==null,"actual natural result original world attributes")
			await capture("05-result")
			break
	var all_controls:=true
	for name in ["keyboard_power","comfort_on","comfort_off","formation","chase","skate","lens_off","lens_on"]:
		all_controls=all_controls and bool(control_receipts.get(name,false))
	ck(captured and comfort_seen and restore_seen and all_controls and rows.size()>=229 and g.state==TireTrials.State.RESULT,"complete actual route with all predeclared rolling controls and natural result (no artificial duration)")
	ck(early_rows==155,"all pre-manual actual rolling source rows")
	if expected:
		ck(early_blocked==0 and early_unframed==0 and early_unsafe==0 and early_excess_steps==0 and early_emergency==0,"actual early full tire, external physical/lip LOS, sphere and original step bound")
		ck(supported_early>100,"actual grounded source support")
		if kind=="high-eye":ck(affected_feed>0,"actual genuine initial high-eye source ground-rise correction")
	elif kind=="lane":
		ck(early_blocked>0,"actual legacy stock/negative lip issue reproduced")
	# Stock inherited handheld original excess-step RED is recorded,
	# not waived or reported as new safety qualification.
	ck(not rows.is_empty() and float(rows.back().tire.pos[0])>TireTrials.START_X+3.,"genuine physical travel")
	key(KEY_R)
	for i in 6:await observer.observed
	ck(g.state==TireTrials.State.AIM and cam.attributes==null,"actual reset restores READY")
	await capture("06-reset")
	raw_file.flush();raw_file.close();frame_file.close();g.trace.close()
	var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"source":source,"mode":mode,"arm":arm,"kind":kind,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_rendering_device().get_device_name(),"raw_rows":rows,"frames":frames,"control_receipts":control_receipts,"early_rows":early_rows,"early_blocked":early_blocked,"early_unframed":early_unframed,"early_unsafe":early_unsafe,"early_excess_steps":early_excess_steps,"early_emergency":early_emergency,"actual_affected_feed_rows":affected_feed,"supported_early":supported_early,"checks":checks,"failed":failed},"\t")+"\n")
	f.close();quit(1 if failed>0 else 0)
