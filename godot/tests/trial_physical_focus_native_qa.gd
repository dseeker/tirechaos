extends SceneTree
# Dormant native-only QA. Ordinary TireTrials scenes and public keyboard
# controls. No body/solver/score/camera pose writes. Real framebuffer only.
const Focus=preload("res://scripts/trial_physical_focus.gd")
var g:TireTrials
var cam:Camera3D
var settings:Node
var out:=""
var source:=""
var mode:=""
var arm:=""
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
func sample()->Dictionary:
	var tire:=g.active_tire
	var d:=Focus.subject_depth(cam,tire)
	var a:=cam.attributes as CameraAttributesPhysical
	var active:=a!=null and a==g.physical_focus.physical
	var b:Array=[]
	for n in g.pins+g.stones:
		if is_instance_valid(n):b.append(rb(n))
	var baseline:CameraAttributesPhysical=g.trial_exposure
	var ev:float=pow(baseline.exposure_aperture,2.)*baseline.exposure_shutter_speed/baseline.exposure_sensitivity
	var optics:Dictionary={"active":active,"mesh_depth":[d.x,d.y],"subject_visible":d!=Vector2.ZERO,"stage_ev":ev,"effective_ev":pow(a.exposure_aperture,2.)*a.exposure_shutter_speed/a.exposure_sensitivity if active else ev,"effective_iso":a.exposure_sensitivity if active else baseline.exposure_sensitivity,"effective_multiplier":a.exposure_multiplier if active else baseline.exposure_multiplier,"stage_ap":baseline.exposure_aperture,"stage_shutter":baseline.exposure_shutter_speed}
	if active:
		var lim:=CinematicLens.dof_limits(a.frustum_focal_length,a.exposure_aperture,a.frustum_focus_distance)
		optics.merge({"focal_mm":a.frustum_focal_length,"focus":a.frustum_focus_distance,"aperture":a.exposure_aperture,"physical_fov":a.get_fov(),"physical_near":a.frustum_near,"physical_far":a.frustum_far,"estimated_limits":[lim.x,lim.y]})
	return {"tick":g.elapsed_ticks,"state":g.state,"shot":g.shot,"aim":g.aim,"power":g.power,"offset":g.offset,"camera_choice":g.camera_choice,"tire":rb(tire) if is_instance_valid(tire) else {},"bodies":b,"score":g.bowling_score,"curl_scores":g.curling_score.duplicate(),"result":g.last_result.duplicate(true),"pose":[v(cam.global_position),v(cam.global_basis.x),v(cam.global_basis.y),v(cam.global_basis.z)],"fov":cam.fov,"near":cam.near,"far":cam.far,"projection":str(cam.get_camera_projection()),"hud":hud(),"optics":optics,"comfort":bool(settings.values.get("reduce_motion",false)),"lens_allowed":g.lens_fx.allowed}
func mesh_region(n:MeshInstance3D)->Dictionary:
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var dz:=Vector2(INF,0.)
	var a:=n.get_aabb()
	for i in range(8):
		var p:=n.to_global(a.get_endpoint(i));var depth:float=-cam.to_local(p).z
		if depth<=cam.near:return {}
		var screen:=cam.unproject_position(p)
		lo=lo.min(screen);hi=hi.max(screen);dz.x=minf(dz.x,depth);dz.y=maxf(dz.y,depth)
	var r:=Rect2(lo,hi-lo)
	var viewport:=cam.get_viewport().get_visible_rect()
	if not viewport.encloses(r) or r.size.x<3. or r.size.y<8.:return {}
	for node in [g.round_label.get_parent().get_parent(),g.score_label.get_parent().get_parent(),g.dock_panel]:
		if node is Control and node.is_visible_in_tree() and r.intersects(node.get_global_rect()):return {}
	return {"rect":rect(r),"depth":[dz.x,dz.y],"mesh":str(n.name),"world_center":v(n.to_global(a.get_center()))}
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
	var regions:Array=[]
	for n in g.get_children():
		if n is MeshInstance3D:
			var r:=mesh_region(n)
			if not r.is_empty():regions.append(r)
	var tire_regions:Array=[]
	if is_instance_valid(g.active_tire):
		for n in g.active_tire.get_children():
			if n is MeshInstance3D:
				var r:=mesh_region(n)
				if not r.is_empty():tire_regions.append(r)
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
	frames.append({"label":label,"row":before,"sha256":FileAccess.get_sha256(p),"size":[im.get_width(),im.get_height()],"viewport":rect(cam.get_viewport().get_visible_rect()),"tire_regions":tire_regions,"arena_mesh_regions":regions,"opaque_hud_regions":opaque_hud_regions()})
	frame_file.store_line(JSON.stringify(frames.back()));frame_file.flush()
	RenderingServer.render_loop_enabled=false
	paused=false
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):mode=a.trim_prefix("--scene=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--focus-arm="):arm=a.trim_prefix("--focus-arm=")
	if mode not in ["tire_bowling","tire_curling"] or arm not in ["stock","negative","positive"] or source.length()!=40 or out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	var args:=OS.get_cmdline_user_args()
	var expected:=arm=="positive"
	ck(ExperimentalFeatures.runtime_requested(&"trial_physical_focus_review")==expected,"exact declared option arm")
	ck((("--trial-physical-focus-review" in args)==(arm!="stock")) and (("--no-trial-physical-focus-review" in args)==(arm=="negative")),"exact flag controls")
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
	ck(g.state==TireTrials.State.AIM and cam.attributes==null,"actual clean READY original world attributes")
	await capture("00-ready")
	var target_power:=12. if mode=="tire_bowling" else 6.5
	for i in roundi((target_power-g.power_slider.value)/.25):key(KEY_W)
	control_receipts["keyboard_power"]=absf(g.power-target_power)<.001 and g.aim==0. and g.offset==0.
	ck(control_receipts.keyboard_power,"actual keyboard aim/power legal")
	key(KEY_SPACE)
	var last_tick:=-1
	var active_count:=0
	var outside_count:=0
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
		var opt:Dictionary=row.optics
		if opt.active:
			active_count+=1
			ck(expected and opt.subject_visible and not row.comfort and row.lens_allowed and g.state==TireTrials.State.ROLLING,"true rolling visible source only")
			ck(absf(opt.effective_ev-opt.stage_ev)<.00001 and absf(opt.physical_fov-row.fov)<.0001 and absf(opt.physical_near-row.near)<.000001 and opt.physical_far==row.far,"actual FOV clip EV preserved")
		elif not opt.subject_visible and g.state==TireTrials.State.ROLLING:outside_count+=1
		# All controls are exercised while genuinely ROLLING, before a
		# normal 12 m/s Bowling shot can reach the pin deck and settle.
		if g.state==TireTrials.State.ROLLING:
			if t==48:await capture("01-rolling")
			if t==96:await capture("02-rolling-later");captured=true
			if t==108:settings.set_value("reduce_motion",true,false)
			if t==120:
				comfort_seen=true
				control_receipts["comfort_on"]=row.comfort and not opt.active
				ck(control_receipts.comfort_on,"actual comfort clears physical owner")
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
				control_receipts["lens_off"]=not opt.active and not row.lens_allowed
				ck(control_receipts.lens_off,"actual L clears physical owner")
			if t==216:key(KEY_L)
			if t==228:
				control_receipts["lens_on"]=row.lens_allowed
				ck(control_receipts.lens_on,"actual L restores lens policy")
		if g.state==TireTrials.State.RESULT:
			ck(not opt.active and cam.attributes==null,"actual natural result restores world attributes")
			await capture("05-result")
			break
	var all_controls:=true
	for name in ["keyboard_power","comfort_on","comfort_off","formation","chase","skate","lens_off","lens_on"]:
		all_controls=all_controls and bool(control_receipts.get(name,false))
	ck(captured and comfort_seen and restore_seen and all_controls and rows.size()>=229 and g.state==TireTrials.State.RESULT,"complete actual route with all predeclared rolling controls and natural result (no artificial duration)")
	var focused_frame:=false
	for frame in frames:
		if frame.label in ["01-rolling","02-rolling-later","04-comfort-restored"] and frame.row.optics.active:focused_frame=true
	ck(focused_frame if expected else not focused_frame,"actual original rolling focus frame only positive")
	ck(active_count>0 if expected else active_count==0,"actual optical owner only positive")
	ck(not rows.is_empty() and float(rows.back().tire.pos[0])>TireTrials.START_X+3.,"genuine physical travel")
	key(KEY_R)
	for i in 6:await observer.observed
	ck(g.state==TireTrials.State.AIM and cam.attributes==null,"actual reset restores READY")
	await capture("06-reset")
	raw_file.flush();raw_file.close();frame_file.close()
	var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"source":source,"mode":mode,"arm":arm,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_rendering_device().get_device_name(),"raw_rows":rows,"frames":frames,"control_receipts":control_receipts,"actual_active_rows":active_count,"actual_offscreen_rows":outside_count,"checks":checks,"failed":failed},"\t")+"\n")
	f.close();quit(1 if failed>0 else 0)
