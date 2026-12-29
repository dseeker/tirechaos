extends SceneTree
## Source-only read-only actual Speed Demon camera framing witness.
## No camera transform, tire pose, solver state, scoring or shader writes.
## This does not claim native optics or accept a rendered take.
const GATE_FONT:Font=preload("res://assets/fonts/BebasNeue-Regular.ttf")
var checks:=0
var bad:=0
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func ticks(n:int)->void:
	for i in n:await physics_frame
func press(g:AdvancedTireTrials,key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true
	g._unhandled_key_input(e)
func sphere(cam:Camera3D,point:Vector3,radius:float,role:String)->Dictionary:
	var p:=cam.to_local(point)
	return {"role":role,"world":LabTrace.vec(point),"camera_local":LabTrace.vec(p),"radius":radius,"depth_minus_radius":-p.z-radius}
func subject_rows(g:AdvancedTireTrials)->Array[Dictionary]:
	var b:=g.tire
	var cam:=g.camera
	var out:Array[Dictionary]=[sphere(cam,b.global_position,sqrt(g._trial_radius()*g._trial_radius()+g._trial_width()*g._trial_width()*.25),"tire")]
	var cp:=g.goal
	var hw:=g.course_width*.44
	var idx:=g.next_checkpoint
	if idx>=0 and idx<g.checkpoints.size() and idx<g.checkpoint_half_widths.size():
		cp=g.checkpoints[idx];hw=g.checkpoint_half_widths[idx]
	elif idx!=g.checkpoints.size():return out
	var along:=cp.x-b.global_position.x
	if not is_finite(hw) or hw<=0. or along< -2. or along>maxf(32.,hw*2.):return out
	for side in [-1.,1.]:out.append(sphere(cam,cp+Vector3(0,1.2,side*hw),1.21,"post"))
	var words:="FINISH" if idx==g.checkpoints.size() else "GATE %02d"%(idx+1)
	var marker_size:=GATE_FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_CENTER,-1,64)*.012
	out.append(sphere(cam,cp+Vector3(-.09,2.62,0),maxf(.65,marker_size.length()*.5+.10),"marker"))
	return out
func independent_cap(cam:Camera3D,subjects:Array[Dictionary])->float:
	var sz:=cam.get_viewport().get_visible_rect().size
	if cam.keep_aspect!=Camera3D.KEEP_HEIGHT or sz.x<=0. or sz.y<=0.:return 0.
	var aspect:=sz.x/sz.y
	var need:=.001
	for item in subjects:
		var q:Array=item.camera_local
		var r:float=item.radius
		var depth:float=item.depth_minus_radius
		if depth<=cam.near+.04:return 0.
		need=maxf(need,maxf((absf(q[1])+r)/depth,(absf(q[0])+r)/(depth*aspect))/.86)
	return 12./need
func observe(g:AdvancedTireTrials,i:int)->void:
	var cam:=g.camera
	var b:=g.tire
	var subjects:=subject_rows(g)
	var cap:=independent_cap(cam,subjects)
	var plan:=g.advanced_optics.plan(cam,g.camera_choice,b,g._trial_radius(),g._trial_width(),g.pole,g.checkpoints,g.checkpoint_half_widths,g.next_checkpoint,g.goal,g.course_width*.44,1.0)
	var measured_cap:=float(plan.get("cap_mm",-1.))
	var cap_match:=is_finite(cap) and absf(measured_cap-cap)<.002
	rows.append({"sample":i,"physics_tick":Engine.get_physics_frames(),"actual_elapsed":g.elapsed,"camera_choice":g.camera_choice,"camera_position":LabTrace.vec(cam.global_position),"camera_basis":[LabTrace.vec(cam.global_basis.x),LabTrace.vec(cam.global_basis.y),LabTrace.vec(cam.global_basis.z)],"camera_fov":cam.fov,"drone":g.formation.snapshot(),"tire_position":LabTrace.vec(b.global_position),"tire_velocity":LabTrace.vec(b.linear_velocity),"checkpoint":g.next_checkpoint,"subjects":subjects,"actual_policy_cap_mm":measured_cap,"independent_cap_mm":cap,"cap_matches":cap_match,"safe":plan.safe,"reason":plan.get("reason","safe"),"label":plan.get("label","stock"),"paired":plan.get("paired_required",false),"actual_native_attributes":cam.attributes!=null})
func run()->void:
	if "--execute-speed-formation-diagnostic" not in OS.get_cmdline_user_args():quit(2);return
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:quit(3);return
	await scene_changed;await ticks(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	check(nav.hub.visible and nav.hub.cards[10].is_visible_in_tree(),"actual Speed public card")
	nav.hub.cards[10].pressed.emit()
	var g:AdvancedTireTrials=null
	for i in 300:
		await process_frame
		if current_scene is AdvancedTireTrials and current_scene.scene_file_path=="res://scenes/speed_demon.tscn":g=current_scene as AdvancedTireTrials;break
	if g==null:quit(4);return
	await ticks(5)
	check(g.advanced_optics.configured and g.camera_choice==0 and g.state==AdvancedTireTrials.State.AIM,"actual optical policy and stock aim before launch")
	var h:=g.timing_hud as GolfTimingHUD
	check(is_instance_valid(h) and h.set_button.is_visible_in_tree() and not h.set_button.disabled,"actual TimingHUD manual launch control")
	for i in 100:
		if absf(g.power-9.)<.01:break
		press(g,KEY_W if g.power<9. else KEY_S)
	check(absf(g.power-9.)<.01 and absf(g.aim)<.01 and absf(g.offset)<.01,"actual 9m/s centred public shot")
	h.set_button.pressed.emit()
	check(g.state==AdvancedTireTrials.State.RUNNING,"actual natural solver launch")
	await ticks(60)
	var pos:=g.tire.global_transform
	var vel:=g.tire.linear_velocity
	var spin:=g.tire.angular_velocity
	var score:=g.score
	var clock:=g.elapsed
	press(g,KEY_C)
	check(g.camera_choice==1 and g.drone_enabled and pos==g.tire.global_transform and vel==g.tire.linear_velocity and spin==g.tire.angular_velocity and score==g.score and clock==g.elapsed,"actual C Formation selection no synchronous physics/score changes")
	# Preserve original 60 ticks then retain actual public Formation for a
	# complete 14-second flight cycle (no forced camera placement).
	for i in 1680:
		if g.state!=AdvancedTireTrials.State.RUNNING:break
		await physics_frame
		if i<60 or i%12==0:observe(g,i)
	check(rows.size()>=60 and rows[-1].sample>=1600,"actual rolling Formation full-cycle sample")
	var good:=0;var early:=0;var later:=0;var pair_reject:=0;var alone_reject:=0;var native:=0;var caps_ok:=true
	for row in rows:
		caps_ok=caps_ok and row.cap_matches and row.camera_choice==1
		native+=int(row.actual_native_attributes)
		if row.safe:
			good+=1
			if row.sample<60:early+=1
			else:later+=1
		elif row.paired:pair_reject+=1
		else:alone_reject+=1
	check(caps_ok,"independent physical perspective bounds agree with exact runtime cap per observed actual pose")
	check(native==0 if DisplayServer.get_name()=="headless" else true,"headless not falsely binding actual lens")
	# Keep exact conservative acceptance policy; this diagnostic may report
	# zero safe frames and is not an art or native-lens gate.
	press(g,KEY_C);press(g,KEY_C)
	check(g.camera_choice==0,"actual C cycle returns Skate")
	for i in ceili(g.course_limit*120)+1200:
		if g.state!=AdvancedTireTrials.State.RUNNING:break
		await physics_frame
	check(g.state==AdvancedTireTrials.State.RESULT and g.last_result.get("finished",false) and int(g.last_result.get("checkpoints",0))==14 and g.score==1529,"actual full 14-gate natural result and 1529 score retained")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	print("SPEED FORMATION DIAGNOSTIC ",JSON.stringify({"rows":rows,"safe":good,"early_safe":early,"later_safe":later,"paired_reject":pair_reject,"solo_reject":alone_reject,"native_attributes":native,"result":g.last_result,"checks":checks,"failures":bad,"native_raster_proven":false}))
	quit(int(bad>0))
