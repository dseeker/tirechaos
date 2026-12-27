extends SceneTree
# Actual game controls, legal ordinary launch and real selectable Avalanche
# preview. No tire/camera transform writes, no injected hits or score.
const Runtime=preload("res://scripts/career_runtime.gd")
var failures:=0
var checks:=0
var output:=""
var expected:=false
var capture_count:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func ticks(n:int)->void:
	for i in n:await physics_frame
func key(code:Key)->void:
	var press:=InputEventKey.new();press.keycode=code;press.physical_keycode=code;press.pressed=true
	Input.parse_input_event(press);await process_frame
	var release:=InputEventKey.new();release.keycode=code;release.physical_keycode=code;release.pressed=false
	Input.parse_input_event(release);await process_frame
func rect_record(c:Control)->Array:
	var r:=c.get_global_rect();return [r.position.x,r.position.y,r.size.x,r.size.y]
func visible_inside(c:Control,viewport_rect:Rect2)->bool:
	return is_instance_valid(c) and c.is_visible_in_tree() and viewport_rect.grow(2.).encloses(c.get_global_rect())
func snap(label:String)->void:
	if output.is_empty():return
	paused=true
	RenderingServer.viewport_set_active(root.get_viewport_rid(),true)
	RenderingServer.render_loop_enabled=true
	for i in 12:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image!=null and not image.is_empty() and image.save_png(output.path_join(label+".png"))==OK,"actual native screenshot "+label)
	print("HUD_FRAME ",JSON.stringify({"label":label,"pixels":[image.get_width(),image.get_height()],"viewport":[root.get_visible_rect().size.x,root.get_visible_rect().size.y],"window":[DisplayServer.window_get_size().x,DisplayServer.window_get_size().y]}))
	RenderingServer.render_loop_enabled=false
	RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	paused=false;capture_count+=1
func inspect_descent(g:Node3D,label:String)->void:
	var hud:DescentHUDArt=g.hud_art
	var actual:=hud is CinematicHUDArt
	check(actual==expected,"actual selected vector HUD backend "+label)
	var r:=root.get_visible_rect()
	var span:=DescentHUDArt.objective_span(r.size)
	var objective:Control=g.objective_column
	var ob:=objective.get_global_rect()
	check(visible_inside(objective,r) and ob.position.x>=span.x-2. and ob.end.x<=span.y+2.,"actual central objectives safe span "+label)
	if g.state=="READY":
		check(visible_inside(g.launch_controls,r) and visible_inside(g.power_slider,r) and visible_inside(g.aim_slider,r) and visible_inside(g.launch_button,r),"actual launch controls fully inside viewport "+label)
		check(g.launch_controls.get_global_rect().grow(2.).encloses(g.launch_button.get_global_rect()),"actual launch button in its unchanged interactive dock")
	var d:={"label":label,"backend":actual,"state":g.state,"score":g.stage_score,"combo":g.combo,"hits":g.impact_count,"path":g.total_path,"speed":g.tire.linear_velocity.length(),"position":LabTrace.vec(g.tire.global_position),"spin":LabTrace.vec(g.tire.angular_velocity),"power":g.power_slider.value,"aim":g.aim_slider.value,"objective":rect_record(objective),"launch":rect_record(g.launch_controls),"power_rect":rect_record(g.power_slider),"fire_rect":rect_record(g.launch_button),"viewport":[r.size.x,r.size.y],"camera":LabTrace.vec(g.camera.global_position),"fov":g.camera.fov}
	if actual:d["visual"]=hud.visual_snapshot()
	print("HUD_DESCENT ",JSON.stringify(d))
func inspect_storm(g:AvalancheGame,label:String)->void:
	var r:=root.get_visible_rect()
	check(visible_inside(g.title_card,r) and visible_inside(g.score_card,r) and visible_inside(g.control_dock,r),"actual storm controls in safe viewport "+label)
	var title:=g.title_card.get_global_rect();var score:=g.score_card.get_global_rect()
	check(title.end.x<r.size.x*.40 and score.position.x>r.size.x*.60,"actual upper central storm terrain unobstructed "+label)
	if expected:check(score.end.y<=82.5,"actual top-right storm card clears browser Settings safe edge")
	check(not g._hud_covers(r.position+Vector2(r.size.x*.5,r.size.y*.32)),"actual viewport central storm map available for pointer "+label)
	print("HUD_STORM ",JSON.stringify({"label":label,"phase":g.phase,"title":rect_record(g.title_card),"score":rect_record(g.score_card),"dock":rect_record(g.control_dock),"viewport":[r.size.x,r.size.y],"dock_alpha":g.control_dock.modulate.a,"camera":g.camera_mode,"released":g.released,"hits":g.hits,"score_value":g.score_base,"preview":g.preview_mode}))
func wait_scene(path:String)->Node:
	for i in 1200:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.scene_file_path==path:return current_scene
	return null
func click_button(btn:Button)->void:
	btn.grab_focus();await key(KEY_ENTER)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg=="--expect-hud-motion":expected=true
	if DisplayServer.get_name()=="headless":output=""
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		RenderingServer.render_loop_enabled=false;RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	var save_before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("contact_shadows",false,false)
	change_scene_to_file("res://scenes/descent_next_gen.tscn");await scene_changed;await ticks(6)
	var g:Node3D=current_scene
	g.career.read_only=true
	for i in 6:
		g.career.progress.clean_stars[i]=3
		g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	check(g._career_set_stage(0,Runtime.Progress.Mode.CAREER),"actual unlocked Irish career stage")
	g._select_tire(9);await ticks(20)
	var initial:Vector3=g.tire.global_position
	check(g.tire.freeze and g.state=="READY","actual legal career launch ready")
	var slider:HSlider=g.power_slider
	slider.grab_focus();await key(KEY_HOME)
	check(is_equal_approx(slider.value,slider.min_value),"real keyboard Home changes launch power to minimum")
	await key(KEY_END)
	check(is_equal_approx(slider.value,slider.max_value),"real keyboard End changes launch power to maximum")
	var target:=lerpf(slider.min_value,slider.max_value,.85)
	var steps:=roundi((slider.max_value-target)/slider.step)
	for i in steps:await key(KEY_LEFT)
	check(absf(slider.value-target)<=slider.step+.001 and is_equal_approx(g.speed,slider.value),"real slider arrows set ordinary 85 percent launch power")
	var aim:HSlider=g.aim_slider;var original_aim:=aim.value
	aim.grab_focus();await key(KEY_RIGHT)
	check(aim.value>original_aim,"real keyboard changes launch direction")
	await key(KEY_LEFT)
	check(is_equal_approx(aim.value,original_aim),"real keyboard restores launch direction")
	inspect_descent(g,"ready");await snap("00-descent-ready")
	g.slow_enabled=false
	await click_button(g.launch_button);await ticks(1)
	check(g.state=="RUNNING" and not g.tire.freeze,"real focused Launch button emits ordinary release")
	for i in 1800:
		await ticks(1)
		if g.total_path>=24. or g.state!="RUNNING":break
	check(g.total_path>=24. and g.tire.global_position.distance_to(initial)>15. and g.stage_score>0 and g.impact_count>0,"real ordinary career tire hits an actual target and earns score")
	inspect_descent(g,"hit");await snap("01-descent-real-hit")
	if expected:
		var h:CinematicHUDArt=g.hud_art
		var witness:=h.visual_snapshot()
		check(float(witness.displayed_speed)>0. and absf(float(witness.displayed_speed)-g.tire.linear_velocity.length()*3.6)<.5 and float(witness.score)==g.stage_score,"actual true numeric speed and observed score")
		check(float(witness.impact_pulse)>0. or float(witness.score_pulse)>0.,"actual impact/score colour motion is active on real collision")
		settings.set_value("reduce_motion",true,false);await ticks(5)
		var reduced:=h.visual_snapshot()
		check(bool(reduced.reduced) and float(reduced.impact_pulse)==0. and float(reduced.score_pulse)==0. and is_equal_approx(float(reduced.gauge_speed),float(reduced.displayed_speed)),"actual reduce motion snaps gauge and suppresses both pulses")
		inspect_descent(g,"reduced");await snap("02-descent-reduced")
	settings.set_value("reduce_motion",false,false)
	var nav:=root.get_node("ModeNavigation")
	await key(KEY_F8);await process_frame
	check(nav.hub.visible and nav.hub.cards[1].visible,"actual global menu exposes Avalanche card")
	await click_button(nav.hub.cards[1])
	var storm:=await wait_scene("res://scenes/avalanche.tscn") as AvalancheGame
	if not storm:check(false,"actual Avalanche scene selected");quit(2);return
	await ticks(12)
	check(storm.phase=="PLANNING","actual Avalanche planning mode")
	inspect_storm(storm,"planning");await snap("03-avalanche-planning")
	var example:Button
	var preview:Button
	for b in storm.planning_actions.get_children():
		if b is Button and b.text=="EXAMPLE":example=b
		if b is Button and b.text=="PREVIEW 5":preview=b
	if not example or not preview:check(false,"actual storm example/preview buttons");quit(3);return
	await click_button(example);await ticks(12)
	check(storm.layout.size()>0,"real Example button places authored plan")
	await click_button(preview);await ticks(3)
	check(storm.phase in ["COUNTDOWN","PREVIEW","RELEASE"],"real Preview 5 button triggers storm")
	if expected:
		check(storm.control_dock.modulate.a>=.70 and storm.control_dock.modulate.a<=1.,"actual visual-only phase alpha")
		settings.set_value("reduce_motion",true,false);await ticks(5)
		check(is_equal_approx(storm.control_dock.modulate.a,1.),"actual storm reduce motion settles dock immediately")
	for i in 3600:
		await ticks(1)
		if storm.released>0 or storm.phase=="RESULTS":break
	check(storm.released>0 and storm.preview_mode,"actual preview releases real physical tire")
	var old_camera:String=storm.camera_mode
	await key(KEY_C);await ticks(3)
	check(storm.camera_mode!=old_camera,"actual manual camera key changes Avalanche camera")
	inspect_storm(storm,"active");await snap("04-avalanche-active")
	await key(KEY_F8);await process_frame
	check(nav.hub.visible,"actual main menu accessible during Avalanche")
	await click_button(nav.hub.cards[0])
	var descent:=await wait_scene("res://scenes/descent_next_gen.tscn")
	check(is_instance_valid(descent),"actual navigation returns to descent without restart")
	var save_after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(save_before==save_after,"actual career records not changed by UI review")
	print("HUD_SUMMARY ",JSON.stringify({"checks":checks,"failures":failures,"captures":capture_count,"candidate":expected,"save_preserved":save_before==save_after}))
	if is_instance_valid(current_scene):
		for child in current_scene.find_children("*","AudioStreamPlayer3D",true,false):child.stop();child.stream=null
		for child in current_scene.find_children("*","AudioStreamPlayer",true,false):child.stop();child.stream=null
		current_scene.queue_free()
	for i in 12:await process_frame
	OS.delay_msec(300)
	for i in 6:await process_frame
	if not output.is_empty():
		RenderingServer.viewport_set_active(root.get_viewport_rid(),true)
		RenderingServer.render_loop_enabled=true
		for i in 4:await RenderingServer.frame_post_draw
	quit(1 if failures>0 else 0)
