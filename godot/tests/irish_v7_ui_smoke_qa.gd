extends SceneTree
# Actual native READY/running UI review on the ordinary next-gen game.
# No camera pose writes, solver/score injection, or fabricated screenshots.
const WIDTH:=1280
const HEIGHT:=720
var checks:=0
var failures:=0
var raw:String
var game:Node3D
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func arg(prefix:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return ""
func wait_frames(n:int)->void:
	for i in n:await process_frame
func click_at(p:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true);await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed
		root.push_input(e,true);await process_frame
func click(c:Control)->void:await click_at(c.get_global_rect().get_center())
func key(code:int)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed
		root.push_input(e,true);await process_frame
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func rect(c:Control)->Array:
	var r:=c.get_global_rect();return [r.position.x,r.position.y,r.size.x,r.size.y]
func save_hash()->String:
	return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func body()->Dictionary:
	var t:RigidBody3D=game.tire
	return {"tick":game.tick,"time":game.time,"state":game.state,"run":game.run_id,"shots":game.shots,"position":vec(t.global_position),"velocity":vec(t.linear_velocity),"angular":vec(t.angular_velocity),"score":game.stage_score,"hits":game.career_hits.hits.size(),"path":game.total_path,"aim":game.aim_slider.value,"power":game.power_slider.value}
func frozen_state()->Dictionary:
	var d:=body();d.erase("tick");d.erase("time");return d
func ids()->Array:return [game.aim_slider.get_instance_id(),game.power_slider.get_instance_id(),game.launch_button.get_instance_id()]
func signal_counts()->Array:return [game.aim_slider.value_changed.get_connections().size(),game.power_slider.value_changed.get_connections().size(),game.launch_button.pressed.get_connections().size()]
func modes_button()->Button:
	for n in game.launch_controls.find_children("*","Button",true,false):
		if n is Button and (n.text=="MODES" or n.name=="CareerModesButton"):return n
	return null
func ready_geometry()->Dictionary:
	var dock:Control=game.launch_controls
	var nav:Control=root.get_node("ModeNavigation").main_menu_button
	var area:=root.get_visible_rect()
	var targets:Array[Control]=[]
	for n in dock.find_children("*","Control",true,false):
		if not n.is_visible_in_tree():continue
		if n is BaseButton or n is HSlider:targets.append(n)
	if game.career_launch_review_active():
		targets.append(game.career_launch_instrument.angle);targets.append(game.career_launch_instrument.power)
	var inside:=area.grow(1.).encloses(dock.get_global_rect());var overlap:=false;var rr:Array=[]
	for i in targets.size():
		var c:=targets[i];var r:=c.get_global_rect()
		inside=inside and area.grow(1.).encloses(r) and dock.get_global_rect().grow(1.).encloses(r)
		for j in i:overlap=overlap or r.grow(-.5).intersects(targets[j].get_global_rect().grow(-.5))
		rr.append({"name":String(c.name),"class":c.get_class(),"rect":rect(c),"enabled":not c.disabled if c is BaseButton else true})
	return {"logical_view":[area.size.x,area.size.y],"dock":rect(dock),"nav":rect(nav),"launch":rect(game.launch_button),"visible_targets":rr,"inside":inside,"overlap":overlap,"nav_clear":nav.visible and area.grow(1.).encloses(nav.get_global_rect()) and not nav.get_global_rect().intersects(dock.get_global_rect()),"controls_text":game.controls.text,"controls_line_count":game.controls.get_line_count(),"instrument_active":game.career_launch_review_active(),"stock_active":is_instance_valid(game.career_stock_layout) and game.career_stock_layout.applied}
func capture(label:String,observed_tick:int=-1)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var cam:=root.get_camera_3d()
	var path:=raw.path_join(label+".png")
	ck(img!=null and img.get_width()==WIDTH and img.get_height()==HEIGHT and img.save_png(path)==OK,"actual native original full-size "+label)
	if img!=null and FileAccess.file_exists(path):
		rows.append({"name":label,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":img.get_width(),"height":img.get_height(),"observed_engine_tick":observed_tick,"actual_engine_tick":Engine.get_physics_frames(),"body":body(),"camera":vec(cam.global_position),"basis":[vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)],"fov":cam.fov,"current_camera":String(cam.name),"hud_class":game.hud_art.get_script().resource_path,"launch_controls_visible":game.launch_controls.visible})
		var f:=FileAccess.open(raw.path_join("views.partial.jsonl"),FileAccess.READ_WRITE if FileAccess.file_exists(raw.path_join("views.partial.jsonl")) else FileAccess.WRITE)
		if f!=null:f.seek_end();f.store_line(JSON.stringify(rows.back()));f.close()
	RenderingServer.render_loop_enabled=false
func restore_stock_slider(slider:HSlider,value:float)->bool:
	var r:=slider.get_global_rect();var fraction:=clampf((value-slider.min_value)/(slider.max_value-slider.min_value),0.,1.)
	await click_at(r.position+Vector2(r.size.x*fraction,r.size.y*.5))
	for i in 45:
		if absf(slider.value-value)<.011:break
		await key(KEY_RIGHT if slider.value<value else KEY_LEFT)
	return absf(slider.value-value)<.011
func run()->void:
	var source:=arg("--source-sha=");var arm:=arg("--ui-arm=");raw=arg("--capture-dir=")
	var want:=arm=="positive"
	ck(source.length()==40 and arm in ["stock","positive"] and not raw.is_empty() and OS.get_environment("IRISH_MEADOW_VIEWS_ISOLATED")=="1","exact held source and clean native arm")
	ck(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan","actual native Forward+ software Vulkan")
	ck(save_hash()=="absent" and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"fresh isolated settings and career")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(raw)
	var settings:=root.get_node("PlayerSettings")
	var state:Dictionary=ExperimentalFeatures.snapshot(settings.experimental_values)
	for id:String in ["career_launch_instrument","career_stock_compact_ready","hud_motion_review"]:
		var f:Dictionary=state[id]
		ck(bool(f.runtime_effective)==want and not f.saved and f.cli_locked,"actual exact UI startup flag "+id)
	if change_scene_to_file("res://scenes/descent_next_gen.tscn")!=OK:quit(2);return
	await scene_changed;game=current_scene
	for i in 120:
		await process_frame
		if is_instance_valid(game.tire) and game.state=="READY":break
	await wait_frames(5)
	ck(is_instance_valid(game.tire) and game.state=="READY" and game.biome==0 and game.career.selected_id=="child_bike" and game.tire.freeze,"ordinary actual Irish first career READY")
	ck(game.career_launch_review_active()==want and (not is_instance_valid(game.career_stock_layout) or not game.career_stock_layout.applied),"one exclusive original or instrument READY owner")
	if want:ck(game.hud_art is CinematicHUDArt and game.career_launch_instrument.angle.source==game.aim_slider and game.career_launch_instrument.power.source==game.power_slider and game.launch_button.get_parent()==game.career_launch_instrument,"actual existing cinematic HUD and real instrument, original Range owner")
	else:ck(not game.hud_art is CinematicHUDArt and game.aim_slider.is_visible_in_tree() and game.power_slider.is_visible_in_tree(),"actual old visual and real sliders")
	var before:=body();var frozen_before:=frozen_state();var before_ids:=ids();var before_signals:=signal_counts()
	ck(before_signals==[1,1,1] and before.aim==0 and before.power==12,"actual original one authoritative Launch and two Range signals")
	var geo:=ready_geometry();ck(geo.inside and not geo.overlap and geo.nav_clear,"actual READY buttons contained/nonoverlap and navigation clear")
	await capture("00-actual-ready")
	# Real old Modes behavior intentionally observed, not declared acceptable.
	var nav:=root.get_node("ModeNavigation");var modes:=modes_button()
	ck(is_instance_valid(modes) and modes.is_visible_in_tree(),"actual bottom Modes pointer target")
	if is_instance_valid(modes):await click(modes)
	var observed_modes:Dictionary={"actual_global_menu":nav.hub.visible,"actual_garage":game.career_panel.visible,"help":game.controls.text}
	ck(observed_modes.actual_garage and not observed_modes.actual_global_menu,"actual known legacy Modes misroutes to Career Garage; observed, not editorial acceptance")
	if game.career_panel.visible:await key(KEY_ESCAPE)
	elif nav.hub.visible:await key(KEY_ESCAPE)
	ck(not game.career_panel.visible and not nav.hub.visible and game.state=="READY","actual Modes overlay closed")
	await key(KEY_F8)
	ck(nav.hub.visible and paused and not game.career_panel.visible,"actual F8 opens global Main Menu")
	await key(KEY_ESCAPE)
	ck(not nav.hub.visible and not paused and current_scene==game,"actual Escape resumes same scene")
	await key(KEY_G)
	ck(game.career_panel.visible and not nav.hub.visible,"actual G opens Career Garage")
	await key(KEY_ESCAPE)
	ck(not game.career_panel.visible and game.state=="READY" and frozen_state()==frozen_before and save_hash()=="absent","actual menu/garage round trips preserve READY body/score/launch state and save")
	if want:
		var inst:CareerLaunchInstrument=game.career_launch_instrument
		var r:=inst.angle.get_global_rect()
		await click_at(r.get_center()+Vector2(minf(r.size.x,r.size.y)*.15,-minf(r.size.x,r.size.y)*.33))
		ck(absf(game.aim_slider.value)>1.,"actual instrument pointer changes authoritative angle")
		await click_at(r.get_center()+Vector2(0,-minf(r.size.x,r.size.y)*.33))
		var pslider:HSlider=game.power_slider;var box:=inst.power.get_global_rect()
		await click_at(box.position+Vector2(7.+.7*(box.size.x-14.),box.size.y*.5))
		ck(absf(game.power_slider.value-12.)>.1,"actual instrument pointer changes authoritative power")
		await click_at(box.position+Vector2(7.+(12.-pslider.min_value)/(pslider.max_value-pslider.min_value)*(box.size.x-14.),box.size.y*.5))
		for i in 45:
			if absf(pslider.value-12.)<.011:break
			await key(KEY_RIGHT if pslider.value<12. else KEY_LEFT)
	else:
		ck(await restore_stock_slider(game.aim_slider,15.),"actual stock aim pointer changes authoritative angle")
		ck(await restore_stock_slider(game.aim_slider,0.),"actual stock aim pointer/keyboard")
		ck(await restore_stock_slider(game.power_slider,14.),"actual stock power pointer changes authoritative power")
		ck(await restore_stock_slider(game.power_slider,12.),"actual stock power pointer/keyboard")
	ck(game.state=="READY" and game.tire.freeze and absf(game.aim_slider.value)<.011 and absf(game.power_slider.value-12.)<.011 and ids()==before_ids and signal_counts()==before_signals,"actual identical legal restored aim/power and one authoritative control identity")
	await click(game.launch_button)
	ck(game.state=="RUNNING" and not game.tire.freeze and game.run_id==int(before.run)+1 and game.shots==int(before.shots)-1 and not game.career_launch_review_active(),"one actual pointer launch; both READY owners release")
	var start_tick:=Engine.get_physics_frames()
	for target:int in [40,110,180]:
		while Engine.get_physics_frames()-start_tick<target and game.state=="RUNNING":await physics_frame
		if game.state!="RUNNING":break
		await capture("running-%03d"%target,Engine.get_physics_frames()-start_tick)
	ck(rows.size()==4 and game.total_path>1. and save_hash()=="absent","actual three independent running originals and real natural motion, save unchanged")
	var report:Dictionary={"source":source,"arm":arm,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info(),"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"feature_state":state,"cli_args":Array(OS.get_cmdline_user_args()),"ready_geometry":geo,"observed_legacy_modes":observed_modes,"initial":before,"rows":rows,"checks":checks,"failures":failures,"same_physics_across_render_cadence_claim":false,"editorial_accepted":false}
	game.trace.close()
	var f:=FileAccess.open(raw.path_join("report.json"),FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify(report,"  "));f.close();quit(0 if failures==0 else 1)

