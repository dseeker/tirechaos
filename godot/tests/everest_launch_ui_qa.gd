extends SceneTree
# Native UI test uses the root viewport's actual GUI input path, not emitted
# button signals. Eligibility fixture sets only prior five clean clears.
var checks:=0
var failures:=0
var output:=""
var native:=false
var ready_only:=false
var nav:Node
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func frames(n:int)->void:
	for i in n:await process_frame
func ticks(n:int)->void:
	for i in n:await physics_frame
func key(k:Key)->void:
	var e:=InputEventKey.new();e.keycode=k;e.pressed=true
	root.push_input(e,true);await process_frame
	e=InputEventKey.new();e.keycode=k;root.push_input(e,true);await process_frame
func click_at(p:Vector2)->void:
	var down:=InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_LEFT;down.position=p;down.global_position=p;down.pressed=true
	root.push_input(down,true);await process_frame
	var up:=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;up.position=p;up.global_position=p
	root.push_input(up,true);await process_frame
func click(control:Control)->void:await click_at(control.get_global_rect().get_center())
func slider_click(s:HSlider,f:float)->void:
	var r:=s.get_global_rect()
	await click_at(Vector2(lerpf(r.position.x+5.0,r.end.x-5.0,f),r.get_center().y))
func snap(name:String)->void:
	if not native or output.is_empty():return
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	check(im.save_png(output.path_join(name+".png"))==OK and not im.is_empty(),"actual rendered capture "+name+" "+str(im.get_size()))
	var screen_index:=DisplayServer.window_get_current_screen()
	var screen:=DisplayServer.screen_get_image(screen_index)
	if is_instance_valid(screen) and not screen.is_empty():
		var rect:=Rect2i(DisplayServer.window_get_position()-DisplayServer.screen_get_position(screen_index),DisplayServer.window_get_size())
		if Rect2i(Vector2i.ZERO,screen.get_size()).encloses(rect):
			var window:=screen.get_region(rect)
			check(window.save_png(output.path_join(name+"-window.png"))==OK and window.get_size()==rect.size,"actual native client-area capture "+name+" "+str(window.get_size()))
	RenderingServer.render_loop_enabled=false
func geometry(g:Node,label:String)->void:
	var viewport:=root.get_visible_rect()
	var panel:Rect2=g.launch_panel.get_global_rect()
	var menu:Rect2=nav.main_menu_button.get_global_rect()
	var status:Rect2=g.controls.get_global_rect()
	var telemetry:Rect2=g.hud.panel.get_global_rect()
	print("EVEREST UI GEOMETRY ",label," view=",viewport," panel=",panel," status=",status," menu=",menu," telemetry=",telemetry)
	check(g.launch_panel.visible and viewport.grow(.5).encloses(panel),label+" visible launcher fits viewport")
	check(not panel.intersects(telemetry) and not panel.intersects(menu) and not status.intersects(menu),label+" no launcher/telemetry/navigation/status overlap")
	var controls:Array[Control]=[g.tire_picker,g.power_slider,g.aim_slider,g.launch_button,g.launch_panel.garage_button,g.launch_panel.camera_button,g.launch_panel.reset_button]
	for c in controls:
		check(c.is_visible_in_tree() and panel.grow(.5).encloses(c.get_global_rect()),label+" accessible "+str(c.name))
	for i in controls.size():
		for j in range(i+1,controls.size()):
			if controls[i].get_global_rect().intersects(controls[j].get_global_rect()):
				check(false,label+" overlapping controls "+str(controls[i].name)+"/"+str(controls[j].name))
func natural_terminal(game:Node,profile:CareerProgress,label:String,finishes_before:int,results_before:int)->bool:
	var ended:bool=game.state in ["RUN COMPLETE","OFF MAP"]
	check(ended and game.tire.freeze and game.tire.position.is_finite() and game.path_length>0.0 and int(game.event_counts.get("run_complete",0))==finishes_before+1 and int(game.event_counts.get("career_attempt_result",0))==results_before+1,label+" real terminal and exactly one attempt result")
	if not ended:return false
	var result:Dictionary=game.stage_result
	if game.state=="RUN COMPLETE":
		var rest:Dictionary=game.run_rest.snapshot()
		check(not game.world.outside_map(game.tire.position) and float(rest.rest_seconds)>=2.0 and (rest.supported or rest.sleeping) and float(rest.linear_mps)<=.18 and float(rest.rim_mps)<=.18 and float(rest.rest_drift_m)<=.08 and game.tire.linear_velocity.length()<=.18 and game.tire.angular_velocity.length()*game.radius<=.18,label+" actual supported physical rest within valid terrain")
	else:
		check(game.world.outside_map(game.tire.position) and not bool(result.get("passed",false)) and int(result.get("stars",-1))==0 and profile.clean_stars[5]==0 and result.get("tires",[true]).is_empty() and result.get("abilities",[true]).is_empty() and result.get("liveries",[true]).is_empty() and not bool(result.get("mastery_unlocked",true)),label+" actual outside map denies clear and every award")
	return true
func run()->void:
	native=DisplayServer.get_name()!="headless"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a=="--ready-only":ready_only=true
	if native:RenderingServer.render_loop_enabled=false
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	nav=root.get_node("ModeNavigation")
	change_scene_to_file("res://scenes/everest_nextgen_stage.tscn")
	await scene_changed
	await ticks(8)
	var game:=current_scene
	check(game.state=="LOCKED" and game.launch_panel.visible and game.launch_button.disabled,"fresh user sees locked launcher instead of inert/missing input")
	await click(game.launch_button)
	check(game.state=="LOCKED" and game.launch_serial==0,"actual disabled-button mouse click cannot launch or bypass eligibility")
	var profile:=CareerProgress.new()
	for i in 5:
		profile.clean_stars[i]=2
		profile.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	profile.selected_tire="tractor"
	game.use_profile(profile,CareerProgress.Mode.CAREER,true)
	await ticks(8)
	check(game.state=="READY" and not game.launch_button.disabled and game.tire.freeze,"eligible actual earned tractor awaits deliberate launch")
	check(game.tire_picker.get_item_metadata(game.tire_picker.selected)=="tractor","visible picker reflects authoritative selected tire")
	check(is_equal_approx(game.power,10.0) and is_equal_approx(game.power_slider.value,10.0),"profile/UI range synchronization preserves the legal READY default")
	for i in game.tire_picker.item_count:
		check(str(game.tire_picker.get_item_metadata(i)) not in ["monster_truck","ultra_mining_truck"],"no unearned tier in picker "+str(game.tire_picker.get_item_metadata(i)))
	var sizes:=[Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,810)]
	if not native:sizes=[Vector2i(1600,900)]
	if ready_only:sizes=[Vector2i(1280,720)]
	for d in sizes:
		if native:
			RenderingServer.render_loop_enabled=true
			DisplayServer.window_set_position(Vector2i.ZERO)
			DisplayServer.window_set_size(d)
			await frames(3)
			await RenderingServer.frame_post_draw
			check(DisplayServer.window_get_size()==d,"actual native window %dx%d"%[d.x,d.y])
			RenderingServer.render_loop_enabled=false
		else:root.size=d
		await frames(12)
		geometry(game,"%dx%d"%[d.x,d.y])
		await snap("everest-ready-%dx%d"%[d.x,d.y])
	if ready_only:
		print("EVEREST READY UI QA ",checks," assertions, ",failures," failures")
		quit(1 if failures>0 else 0);return
	# Use the actual navigation button and keyboard return, no scene reset.
	var original:=game
	await click(nav.main_menu_button)
	check(paused and nav.hub.visible,"actual mouse Main Menu opens universal mode hub")
	await key(KEY_ESCAPE)
	check(not paused and current_scene==original and game.state=="READY" and game.career.progress==profile,"menu return preserves READY and the same profile")
	var previous_heading:float=game.heading
	await slider_click(game.aim_slider,.63)
	check(absf(game.heading-previous_heading)>45 and game.tire.freeze and game.state=="READY","actual aim slider click changes choice, not body launch")
	var previous_power:float=game.power
	await slider_click(game.power_slider,.28)
	check(absf(game.power-previous_power)>1 and game.state=="READY" and game.power>=2 and game.power<=10,"actual power slider click changes legal launch speed")
	await key(KEY_D)
	check(is_equal_approx(game.heading,fposmod(game.aim_slider.value,360.0)),"keyboard steering choice and displayed heading stay synchronized")
	await key(KEY_W)
	check(is_equal_approx(game.power,game.power_slider.value),"keyboard power and displayed speed stay synchronized")
	await snap("everest-aim-changed")
	if not native:
		# Web uses Godot's built-in touch-to-mouse setting. Synthetic touch
		# injection exercises that engine path at an exact logical viewport;
		# this does not assert real browser/device hardware coverage.
		var old_emulation:=Input.is_emulating_mouse_from_touch()
		Input.set_emulate_mouse_from_touch(true)
		var prev:float=game.power
		var sr:Rect2=game.power_slider.get_global_rect()
		var pos:=Vector2(sr.position.x+sr.size.x*.65,sr.get_center().y)
		var touch:=InputEventScreenTouch.new()
		touch.index=0;touch.position=pos;touch.pressed=true
		Input.parse_input_event(touch);Input.flush_buffered_events();await process_frame
		touch=InputEventScreenTouch.new();touch.index=0;touch.position=pos;touch.pressed=false
		Input.parse_input_event(touch);Input.flush_buffered_events();await process_frame
		Input.set_emulate_mouse_from_touch(old_emulation)
		check(absf(game.power-prev)>.5 and game.state=="READY","Godot touch-to-mouse emulation adjusts actual slider without launching")
	# Move to the proven legal east trajectory with actual input. Slider
	# click near 90 degrees then focused-arrow presses correct one degree.
	await slider_click(game.aim_slider,90.0/359.0)
	for i in 16:
		if absf(game.heading-90.0)<.1:break
		await key(KEY_RIGHT if game.heading<90.0 else KEY_LEFT)
	await slider_click(game.power_slider,1.0)
	for i in 18:
		if is_equal_approx(game.power,10.0):break
		await key(KEY_W)
	check(is_equal_approx(game.heading,90.0) and is_equal_approx(game.power,10.0),"actual GUI and keyboard choose proven east 10 m/s")
	check(game.launch_serial==0 and game.shots_left==5 and game.stage_score==0,"inputs alone never launch or award points")
	var finishes_before:int=int(game.event_counts.get("run_complete",0))
	var results_before:int=int(game.event_counts.get("career_attempt_result",0))
	await click(game.launch_button)
	await ticks(3)
	check(game.state=="RUNNING" and game.launch_serial==1 and game.shots_left==4 and not game.tire.freeze,"actual visible Launch button releases the correct earned tire")
	check(not game.launch_panel.visible and is_equal_approx(game.heading,90.0) and is_equal_approx(game.power,10.0),"launch panel hides and chosen heading/speed remain authoritative")
	await ticks(120)
	await snap("everest-running")
	# Identical legal east tractor releases can naturally rest or leave
	# the map. Observe the same bounded 300 s as existing GUI retries,
	# never force a terminal or change the hit, score or rest requirements.
	for i in 36000:
		await physics_frame
		if game.state!="RUNNING":break
	check(game.hit_ids.size()>0 and game.physical_hits>0 and game.stage_score>0,"actual untampered button-launched natural run earns physical hits and score")
	var first_terminal:=natural_terminal(game,profile,"first button throw",finishes_before,results_before)
	print("EVEREST UI ROUTE score=",game.stage_score," hits=",game.hit_ids.size()," path=",game.path_length," rest=",game.run_rest.snapshot()," result=",game.state)
	if not first_terminal:
		print("EVEREST LAUNCH UI QA ",checks," assertions, ",failures," failures")
		quit(1);return
	for aim in [120.0,180.0,90.0,60.0]:
		if game.stage_result.get("passed",false):break
		if game.state in ["RUNNING","READY"]:break
		check(game.launch_panel.visible and game.launch_button.text.contains("CONTINUE"),"genuine result offers real Continue action")
		var prior_score:int=game.stage_score
		var prior_hits:int=game.hit_ids.size()
		var prior_shots:int=game.shots_left
		var prior_serial:int=game.launch_serial
		await click(game.launch_button)
		await ticks(3)
		check(game.state=="READY" and game.stage_score==prior_score and game.hit_ids.size()==prior_hits and game.shots_left==prior_shots and game.launch_serial==prior_serial,"actual Continue click returns READY with hit/score/shot carry and no hidden launch")
		check(game.tire_picker.disabled,"same loadout remains locked across throws")
		await slider_click(game.aim_slider,aim/359.0)
		for j in 18:
			if absf(game.heading-aim)<.1:break
			await key(KEY_RIGHT if game.heading<aim else KEY_LEFT)
		await slider_click(game.power_slider,1.0)
		for j in 18:
			if is_equal_approx(game.power,10.0):break
			await key(KEY_W)
		check(is_equal_approx(game.heading,aim) and is_equal_approx(game.power,10.0),"actual GUI selects retry heading %.0f at legal max speed"%aim)
		finishes_before=int(game.event_counts.get("run_complete",0))
		results_before=int(game.event_counts.get("career_attempt_result",0))
		await click(game.launch_button)
		await ticks(3)
		check(game.state=="RUNNING" and prior_shots>0 and game.shots_left==prior_shots-1 and game.launch_serial==prior_serial+1,"retry launches only from actual click and spends exactly one shot")
		for j in 36000:
			await physics_frame
			if game.state!="RUNNING":break
		print("EVEREST UI RETRY aim=",aim," score=",game.stage_score," hits=",game.hit_ids.size()," path=",game.path_length," rest=",game.run_rest.snapshot()," result=",game.state)
		if not natural_terminal(game,profile,"retry %.0f"%aim,finishes_before,results_before):
			print("EVEREST LAUNCH UI QA ",checks," assertions, ",failures," failures")
			quit(1);return
	check(game.state=="RUN COMPLETE" and game.stage_score>=4000 and game.hit_ids.size()>=8 and game.stage_result.get("passed",false),"actual natural button-launched career throws earn unchanged hit/score goals on genuine rest")
	check(game.launch_panel.visible and game.launch_button.text.contains("CONTINUE"),"resting result has visible Continue and Garage actions")
	if game.state!="RUN COMPLETE" or not game.stage_result.get("passed",false) or not game.launch_panel.visible or not game.launch_panel.garage_button.is_visible_in_tree():
		print("EVEREST LAUNCH UI QA ",checks," assertions, ",failures," failures")
		quit(1);return
	await snap("everest-result")
	await click(game.launch_panel.garage_button)
	for i in 240:
		await process_frame
		if current_scene!=original and current_scene!=null:break
	await frames(12)
	var returned:=is_instance_valid(current_scene) and current_scene!=original and current_scene.scene_file_path=="res://scenes/descent_next_gen.tscn"
	check(returned,"actual Garage click returns to career scene")
	if not returned:
		print("EVEREST LAUNCH UI QA ",checks," assertions, ",failures," failures")
		quit(1);return
	check(current_scene.career.progress==profile and current_scene.career_panel.visible and profile.clean_stars[5]>=2,"same earned profile and garage opened after actual Stage6 clear")
	print("EVEREST LAUNCH UI QA ",checks," assertions, ",failures," failures")
	quit(1 if failures>0 else 0)
