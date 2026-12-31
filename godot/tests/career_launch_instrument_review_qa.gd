extends SceneTree
## Actual ordinary career READY public UI route; no state/score/body injection.
## Use isolated profiles; independent comparison must retain every failing arm.
const KEY:=&"career_launch_instrument"
var checks:=0
var bad:=0
var expected:=false
var width:=960
var height:=540
var route:="button"
var observations:Array[Dictionary]=[]
var body_rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,label:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",label)
func frames(n:=3)->void:
	for i in n:await process_frame
func click_at(point:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=point;m.global_position=point;root.push_input(m,true);await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=point;e.global_position=point;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed
		root.push_input(e,true);await process_frame
func click(c:Control)->void:await click_at(c.get_global_rect().get_center())
func touch_at(point:Vector2)->void:
	for pressed in [true,false]:
		var e:=InputEventScreenTouch.new();e.index=0;e.position=point;e.pressed=pressed
		root.push_input(e,true);await process_frame
func key(code:int)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed
		root.push_input(e,true);await process_frame
func fits(c:Control,view:Rect2)->bool:
	return is_instance_valid(c) and c.is_visible_in_tree() and view.grow(1.).encloses(c.get_global_rect())
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func near(a:float,b:float,tol:=.011)->bool:return absf(a-b)<=tol
func ready_state(g:Node3D,shot:int,run_id:int)->bool:
	return g.state=="READY" and g.shots==shot and g.run_id==run_id and g.tire.freeze and not g.dragging
func body(g:Node3D)->Dictionary:
	var t:RigidBody3D=g.tire
	return {"tick":g.tick,"time":g.time,"state":g.state,"shot":g.shots,"run":g.run_id,"position":v3(t.global_position),"basis":[v3(t.global_basis.x),v3(t.global_basis.y),v3(t.global_basis.z)],"velocity":v3(t.linear_velocity),"spin":v3(t.angular_velocity),"score":g.stage_score,"hits":g.career_hits.hits.size(),"path":g.total_path}
func aim_point(control:Control,value:float)->Vector2:
	var r:=control.get_global_rect()
	var radius:=minf(r.size.x,r.size.y)*.33
	var a:=deg_to_rad(value)
	return r.get_center()+Vector2(sin(a),-cos(a))*radius
func power_point(control:Control,slider:HSlider,value:float)->Vector2:
	var r:=control.get_global_rect()
	var f:=clampf((value-slider.min_value)/(slider.max_value-slider.min_value),0.,1.)
	return r.position+Vector2(7.+f*(r.size.x-14.),r.size.y*.5)
func angle_correct(g:Node3D,value:float)->bool:
	var want:=deg_to_rad(value-90. if g._radial_launch() else value)
	return absf(wrapf(float(g.aim)-want,-PI,PI))<.003 and absf(wrapf(float(g.tire.rotation.y)+want,-PI,PI))<.003
func rectrow(c:Control)->Array:
	var r:=c.get_global_rect();return [r.position.x,r.position.y,r.size.x,r.size.y]
func finish(g:Node3D,initial:Dictionary)->void:
	print("CAREER LAUNCH INSTRUMENT ACTUAL ",JSON.stringify({"width":width,"height":height,"expected":expected,"route":route,"initial":initial,"observations":observations,"physical_rows":body_rows,"checks":checks,"failures":bad,"native_raster_proven":false}))
	quit(int(bad>0))
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-career-launch-instrument-qa" not in args:quit(2);return
	var pref:Variant=null
	for a in args:
		if a=="--career-launch-review-expect=on":expected=true
		elif a.begins_with("--career-launch-review-width="):width=int(a.trim_prefix("--career-launch-review-width="))
		elif a.begins_with("--career-launch-review-height="):height=int(a.trim_prefix("--career-launch-review-height="))
		elif a.begins_with("--career-launch-review-route="):route=a.trim_prefix("--career-launch-review-route=")
		elif a=="--career-launch-review-save=on":pref=true
		elif a=="--career-launch-review-save=off":pref=false
	var settings:=root.get_node("PlayerSettings")
	var policy:=ExperimentalFeatures.status(KEY,settings.experimental_values)
	check(not policy.default_on and policy.runtime_effective==expected and settings.experimental_controls.has(String(KEY)),"actual startup request and settings item")
	check(not ExperimentalFeatures.requested(KEY,PackedStringArray(["--career-launch-instrument","--no-career-launch-instrument"]),false),"explicit negative wins")
	if pref is bool:
		check(settings.set_experimental_value(String(KEY),pref),"actual public preference setter")
		check(settings.experimental_values[String(KEY)]==pref and settings.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile persisted preference")
		check(ExperimentalFeatures.runtime_requested(KEY)==expected,"saved toggle never mutates current startup policy")
		print("CAREER LAUNCH INSTRUMENT PREF ",JSON.stringify({"policy":ExperimentalFeatures.status(KEY,settings.experimental_values),"checks":checks,"failures":bad}))
		quit(int(bad>0));return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size=Vector2i(width,height);root.size=Vector2i(width,height)
	await frames(9)
	# Exact public next-gen entry scene, no forced loadout, position or seed.
	if change_scene_to_file("res://scenes/descent_next_gen.tscn")!=OK:quit(3);return
	await scene_changed
	var g:Node3D=current_scene
	for i in 1800:
		await process_frame
		if is_instance_valid(g.tire) and g.state=="READY":break
	await frames(12)
	if not is_instance_valid(g.tire) or g.state!="READY":check(false,"actual public entry reaches READY");finish(g,{});return
	var initial_shots:int=g.shots
	var initial_run:int=g.run_id
	var initial_aim:float=g.aim_slider.value
	var initial_power:float=g.power_slider.value
	var initial:Dictionary={"aim":initial_aim,"power":initial_power,"range":[g.power_slider.min_value,g.power_slider.max_value],"step":g.power_slider.step,"direction_range":[g.aim_slider.min_value,g.aim_slider.max_value],"world_profile":g.world.regional_profile.get_script().resource_path if g.world.regional_profile!=null else "legacy","radial":g._radial_launch(),"tire_id":g.career.selected_id,"body":body(g)}
	var before_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var view:=root.get_visible_rect()
	var nav:=root.get_node("ModeNavigation")
	var menu:Control=nav.main_menu_button
	var old_aim_parent:Control=g.aim_slider.get_parent()
	var old_power_parent:Control=g.power_slider.get_parent()
	var actual_button:Button=g.launch_button
	var dock:Control=g.launch_controls
	check(ready_state(g,initial_shots,initial_run),"actual legal initial frozen READY state")
	check(g.career_launch_review_active()==expected,"actual optional scene UI activation")
	check(fits(menu,view) and not menu.get_global_rect().intersects(dock.get_global_rect()),"actual main navigation separate from launch panel")
	check(fits(actual_button,view) and not actual_button.disabled,"actual original manual launch button visible and accessible")
	if expected:
		var inst:CareerLaunchInstrument=g.career_launch_instrument
		var aim_control:Control=inst.angle
		var power_control:Control=inst.power
		check(inst.angle.source==g.aim_slider and inst.power.source==g.power_slider and actual_button.get_parent()==inst and not old_aim_parent.visible and not old_power_parent.visible,"actual interactive instruments bind original authoritative Range nodes and single original Launch")
		var geometry_ok:=fits(dock,view) and fits(aim_control,view) and fits(power_control,view) and dock.get_global_rect().encloses(aim_control.get_global_rect()) and dock.get_global_rect().encloses(power_control.get_global_rect()) and not aim_control.get_global_rect().intersects(power_control.get_global_rect()) and not aim_control.get_global_rect().intersects(actual_button.get_global_rect()) and not power_control.get_global_rect().intersects(actual_button.get_global_rect())
		check(geometry_ok and minf(aim_control.size.x,aim_control.size.y)>=44. and minf(power_control.size.x,power_control.size.y)>=44.,"actual visible instrument bounds, pointer targets and no overlap")
		observations.append({"stage":"ready","dock":rectrow(dock),"aim":rectrow(aim_control),"power":rectrow(power_control),"launch":rectrow(actual_button),"viewport":[view.size.x,view.size.y]})
		if not geometry_ok:check(false,"actual pointer path is unsafe or clipped; do not bypass");finish(g,initial);return
		var bearings:Array=[0.,90.,180.,270.] if g._radial_launch() else [0.,90.,-90.,179.]
		for bearing in bearings:
			await click_at(aim_point(aim_control,bearing))
			check(absf(wrapf(float(g.aim_slider.value)-bearing,-180.,180.))<=.11 and angle_correct(g,bearing) and ready_state(g,initial_shots,initial_run),"actual compass pointer "+str(bearing)+" changes authoritative launch direction only")
		var touches:=45. if g._radial_launch() else -45.
		await touch_at(aim_point(aim_control,touches))
		check(absf(wrapf(float(g.aim_slider.value)-touches,-180.,180.))<=.11 and angle_correct(g,touches) and ready_state(g,initial_shots,initial_run),"actual screen touch updates legal direction with no launch")
		await click_at(aim_point(aim_control,initial_aim))
		check(near(float(g.aim_slider.value),initial_aim) and angle_correct(g,initial_aim),"actual compass pointer restores original exact legal aim")
		var pslider:HSlider=g.power_slider
		for value in [pslider.min_value,pslider.max_value,initial_power]:
			await click_at(power_point(power_control,pslider,float(value)))
			check(near(pslider.value,float(value)) and near(float(g.speed),float(value)) and ready_state(g,initial_shots,initial_run),"actual pointer meter sets original tire bracket power "+str(value)+" without launch")
		if initial_power>=pslider.max_value-pslider.step:
			await key(KEY_LEFT);check(near(pslider.value,initial_power-pslider.step),"actual focused meter left arrow exact original step")
			await key(KEY_RIGHT)
		else:
			await key(KEY_RIGHT);check(near(pslider.value,initial_power+pslider.step),"actual focused meter right arrow exact original step")
			await key(KEY_LEFT)
		check(near(pslider.value,initial_power) and near(float(g.speed),initial_power) and ready_state(g,initial_shots,initial_run),"actual keyboard restores power without launch")
		# 5 pointer clicks + one touch + 3 mouse clicks + two keys = 30
		# process frames on the pointer path before the final route.
	else:
		check(not is_instance_valid(g.career_launch_instrument) and old_aim_parent.visible and old_power_parent.visible,"stock/explicit negative keep original sliders and no new UI instance")
		# Give the original world the same number of ready process frames
		# without touching state; retain any subsequent solver divergence.
		await frames(30)
	if bad>0:finish(g,initial);return
	var before_launch:Dictionary=body(g)
	observations.append({"stage":"before-launch","physical":before_launch,"aim":g.aim_slider.value,"power":g.power_slider.value})
	if route=="space":
		await key(KEY_SPACE)
	elif route=="drag":
		var point:=Vector2(view.size.x*.53,view.size.y*.37)
		check(not dock.get_global_rect().has_point(point) and not menu.get_global_rect().has_point(point),"actual free-world pointer start outside launch panel and menu")
		var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.position=point;press.global_position=point;press.pressed=true;root.push_input(press,true);await process_frame
		var move:=InputEventMouseMotion.new();move.position=point+Vector2(20.,-10.);move.global_position=move.position;move.relative=Vector2(20.,-10.);move.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(move,true);await process_frame
		check(g.dragging and g.state=="READY" and (not near(float(g.aim_slider.value),initial_aim) or not near(float(g.power_slider.value),initial_power)),"actual original world drag adjusts launch without premature shot")
		var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.position=move.position;release.global_position=move.position;release.pressed=false;root.push_input(release,true);await process_frame
	elif route=="timed":
		await key(KEY_T)
		check(g.challenges.timing_armed and g.state=="READY","actual original T timing armed, no launch")
		for i in 300:
			await process_frame
			if absf(float(g.challenges.release_phase())-.5)<.018:break
		observations.append({"stage":"timing-release","phase":g.challenges.release_phase()})
		await click(actual_button)
		check(not g.challenges.timing_armed,"actual original timing consumed by legal launch")
	else:
		await click(actual_button)
	check(g.state=="RUNNING" and g.run_id==initial_run+1 and g.shots==initial_shots-1 and not g.tire.freeze,"one actual legal launch through original selected input route")
	if g.state!="RUNNING":finish(g,initial);return
	if expected:
		check(not g.career_launch_review_active() and not g.career_launch_instrument.visible and actual_button.get_parent()==g.career_launch_original_line and old_aim_parent.visible and old_power_parent.visible,"actual READY-only adapter restores original non-ready nodes")
	for i in 360:
		await physics_frame
		if g.state!="RUNNING":break
		if int(g.tick)%6==0:body_rows.append(body(g))
	check(body_rows.size()>=30 and g.run_id==initial_run+1,"actual natural solver trajectory retained, one run only")
	check((FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing")==before_save,"ordinary Career save unchanged during bounded launch")
	finish(g,initial)
