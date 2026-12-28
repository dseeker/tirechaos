extends SceneTree
# QA-only actual game garage traversal; no unlock, apply, score or direct
# preview model/camera mutation. Keyboard activates the real visible controls.
const Runtime=preload("res://scripts/career_runtime.gd")
const Observer=preload("res://scripts/garage_detail_qa_observer.gd")
const ART_FLAGS=["--tire-bike-source-v1","--tire-industrial-source-v1","--tire-loader-suv-source-v1","--tire-farm-source-v1","--tire-class-source-v3","--tire-motorcycle-source-v1","--tire-mini-car-source-v1","--tire-performance-car-source-v1","--tire-heavy-truck-source-v1"]
var checks:=0
var failures:=0
var expected:=false
var output:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:int)->void:
	for i in n:await process_frame
func key(code:Key)->void:
	var press:=InputEventKey.new();press.keycode=code;press.physical_keycode=code;press.pressed=true
	Input.parse_input_event(press);await frames(2)
	var release:=InputEventKey.new();release.keycode=code;release.physical_keycode=code;release.pressed=false
	Input.parse_input_event(release);await frames(4)
func enter(button:Button)->void:
	button.grab_focus();await key(KEY_ENTER)
func snap(garage:Control,label:String)->void:
	if output.is_empty():return
	var was_paused:=paused
	paused=true
	RenderingServer.viewport_set_active(root.get_viewport_rid(),true)
	RenderingServer.render_loop_enabled=true
	for i in 4:await RenderingServer.frame_post_draw
	var screen:=root.get_texture().get_image()
	var studio:SubViewport=garage.hero_studio.view
	var detail:=studio.get_texture().get_image()
	check(screen!=null and not screen.is_empty() and screen.save_png(output.path_join(label+"-garage.png"))==OK,"actual native garage screenshot "+label)
	check(detail!=null and not detail.is_empty() and detail.save_png(output.path_join(label+"-studio.png"))==OK,"actual native showroom framebuffer "+label)
	print("GARAGE_DETAIL_FRAME ",JSON.stringify({"label":label,"window":[DisplayServer.window_get_size().x,DisplayServer.window_get_size().y],"garage_pixels":[screen.get_width(),screen.get_height()],"studio_pixels":[detail.get_width(),detail.get_height()]}))
	RenderingServer.render_loop_enabled=false
	RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	paused=was_paused
func inspect(garage:Control,index:int)->void:
	var row:Button=garage.rows[index]
	row.grab_focus();garage.catalog_scroll.ensure_control_visible(row);await frames(6);await key(KEY_ENTER)
	check(garage.inspected==index and garage.hero_studio.item_id==Runtime.Progress.TIRE_IDS[index],"real public locked/earned card inspected "+Runtime.Progress.TIRE_IDS[index])
func identity(a:Dictionary,b:Dictionary,label:String)->void:
	for k in ["id","design","fitting","mesh_hash","mesh_resource","material_resource","art","model_transform","scale","fittings"]:
		check(a.get(k)==b.get(k),"unchanged actual selected resource "+label+" / "+k)
func fit(a:Dictionary,label:String)->void:
	check(bool(a.get("detail",false)) and int(a.get("points",0))>0 and int(a.get("behind",1))==0 and int(a.get("outside",1))==0 and int(a.get("nonfinite",1))==0 and int(a.get("missing_bounds",1))==0,"actual projected vertices + attachments fit "+label)
	check(a.get("scale")==[1.0,1.0,1.0] and is_equal_approx(float(a.get("camera_fov",0.)),46.),"actual unscaled mesh / existing FOV "+label)
func witness(garage:Control,label:String)->Dictionary:
	var w:=Observer.snapshot(garage.hero_studio)
	check(bool(w.get("art",{}).get("source_match",false)),"actual attached material matches composed source "+label)
	print("GARAGE_DETAIL_WITNESS ",JSON.stringify({"label":label,"view":w,"caption":garage.hero_size.text}))
	return w
func game_witness(g:Node3D)->Dictionary:
	return {"equipped":g.career.selected_id,"score":g.stage_score,"shots":g.shots,"state":g.state,"position":g.tire.global_position,"velocity":g.tire.linear_velocity}
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for flag in ART_FLAGS:
		check(flag in args and not (("--no-"+str(flag).trim_prefix("--")) in args),"exact composed art flag "+str(flag))
	if failures>0:quit(2);return
	for arg in args:
		if arg=="--expect-garage-detail":expected=true
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	var before_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	RenderingServer.render_loop_enabled=false;RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	change_scene_to_file("res://scenes/descent_next_gen.tscn");await scene_changed;await frames(15)
	var g:Node3D=current_scene
	g.career.read_only=true
	var before_game:=game_witness(g)
	check(g.state=="READY" and g.tire.freeze,"real career READY without synthetic unlocks")
	# Actual public reduced-motion checkbox, isolated QA profile only.
	var settings:=root.get_node("PlayerSettings")
	await key(KEY_F12)
	check(settings.panel.visible,"actual public Settings")
	if not bool(settings.values.get("reduce_motion",false)):
		var comfort:Button=settings.controls["reduce_motion"]
		await enter(comfort)
	check(bool(settings.values.get("reduce_motion",false)),"actual reduce motion enabled for matched model pose")
	await key(KEY_F12)
	await key(KEY_G)
	if not is_instance_valid(g.career_panel) or not g.career_panel.visible:
		check(false,"actual public garage");quit(2);return
	var garage:Control=g.career_panel
	var studio:SubViewportContainer=garage.hero_studio
	check(is_instance_valid(studio) and is_instance_valid(garage.showroom_scale_button)==expected,"actual optional rendered studio controls and negative fallback")
	if not is_instance_valid(studio):quit(3);return
	if not expected:
		for i in [0,14]:
			await inspect(garage,i)
			var old:=witness(garage,"legacy-"+str(i))
			check(old.get("detail")==false and studio.camera.position==Vector3(0.,1.65,7.25) and garage.hero_size.text.ends_with("TRUE SCALE / FIXED EYE"),"actual original fixed-eye negative view")
			await snap(garage,"legacy-"+str(i))
	else:
		var photographed:=[0,3,7,12,14]
		var fitting_photos:=[0,4,11,14]
		for index in Runtime.Progress.TIRE_IDS.size():
			await inspect(garage,index)
			var id:String=Runtime.Progress.TIRE_IDS[index]
			await enter(garage.preview_tabs[1]);await enter(garage.fitting_buttons[0]);await enter(garage.preview_tabs[0]);await enter(garage.livery_buttons[0])
			await enter(garage.showroom_scale_button)
			var scale:=witness(garage,id+"-stock-scale")
			check(scale.get("design")==0 and scale.get("fitting")==0 and scale.get("detail")==false and studio.camera.position==Vector3(0.,1.65,7.25),"actual stock fixed-eye view "+id)
			if index in photographed:await snap(garage,id+"-stock-scale")
			await enter(garage.showroom_detail_button)
			var detail:=witness(garage,id+"-stock-detail")
			identity(scale,detail,id+"-stock");fit(detail,id+"-stock")
			check(garage.hero_size.text.ends_with("DETAIL FIT / NOT COMPARABLE SCALE") and garage.showroom_turn_row.visible,"actual explicit detail caption "+id)
			await snap(garage,id+"-stock-detail")
			if index in photographed:
				var previous:Vector3=studio.camera.position
				await enter(garage.showroom_turn_row.get_child(0))
				var turned:=witness(garage,id+"-detail-orbit")
				identity(detail,turned,id+"-orbit");fit(turned,id+"-orbit")
				check(studio.camera.position!=previous,"actual camera-only turn "+id)
				await enter(garage.showroom_turn_row.get_child(1))
				check(studio.camera.position.is_equal_approx(previous),"actual inverse turn restores camera "+id)
			# Actual all 30 compatible fitting preview objects; never apply/save.
			await enter(garage.preview_tabs[1])
			for level in [1,2]:
				await enter(garage.fitting_buttons[level])
				var attached:=witness(garage,id+"-fitting-"+str(level)+"-detail")
				fit(attached,id+"-fitting-"+str(level))
				check(int(attached.get("fitting",-1))==level and not attached.get("fittings",[]).is_empty(),"actual non-stock fitting resources "+id)
				check(g.career.fitting_preference_for(id)==0,"actual unlocked/locked preview unchanged preference "+id)
				if index in fitting_photos and level==1:await snap(garage,id+"-fitting-"+str(level)+"-detail")
				await enter(garage.showroom_scale_button)
				var attached_scale:=witness(garage,id+"-fitting-"+str(level)+"-scale")
				identity(attached,attached_scale,id+"-fitting-"+str(level))
				check(studio.camera.position==Vector3(0.,1.65,7.25),"actual fitting restored true-scale eye "+id)
				await enter(garage.showroom_detail_button)
				var refit:=witness(garage,id+"-fitting-"+str(level)+"-refit")
				identity(attached,refit,id+"-fitting-refit-"+str(level));fit(refit,id+"-fitting-refit")
			await enter(garage.fitting_buttons[0])
			await enter(garage.preview_tabs[0])
			if index in photographed:
				await enter(garage.livery_buttons[1])
				var livery:=witness(garage,id+"-livery-detail")
				fit(livery,id+"-actual-livery-preview")
				await enter(garage.showroom_scale_button)
				var livery_scale:=witness(garage,id+"-livery-scale")
				identity(livery,livery_scale,id+"-livery")
				check(g.career.livery_for(id)==0,"actual cosmetic preview never applied "+id)
				await enter(garage.livery_buttons[0])
			await enter(garage.showroom_scale_button)
			var restored:=witness(garage,id+"-final-scale")
			check(restored.get("mesh_hash")==scale.get("mesh_hash") and studio.camera.position==Vector3(0.,1.65,7.25),"actual stock geometry and fixed-eye restore "+id)
			check(game_witness(g)==before_game,"actual gameplay unchanged during inspection "+id)
		# Real window resize only: validate actual responsive SubViewport rather
		# than assuming a viewport ratio. Optional ultrawide composition makes
		# the true logical-width/garage split different; record observed size.
		await inspect(garage,0);await enter(garage.showroom_detail_button)
		var original_window:=DisplayServer.window_get_size()
		var original:=witness(garage,"resize-before")
		DisplayServer.window_set_size(Vector2i(1280,720) if original_window.x>1280 else Vector2i(960,540))
		await frames(30)
		var resized:=witness(garage,"resize-after")
		fit(resized,"actual resized showroom")
		identity(original,resized,"actual resized showroom")
		await snap(garage,"resize-detail")
		DisplayServer.window_set_size(original_window);await frames(30)
		await enter(garage.showroom_scale_button)
		check(studio.camera.position==Vector3(0.,1.65,7.25),"actual resize restores true scale")
	await key(KEY_ESCAPE)
	check(not garage.visible and game_witness(g)==before_game,"actual same gameplay state and equipped tire after garage")
	var after_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(before_save==after_save,"actual career save bytes unchanged")
	print("GARAGE_DETAIL_SUMMARY ",JSON.stringify({"candidate":expected,"checks":checks,"failures":failures,"save_preserved":before_save==after_save}))
	await frames(4)
	quit(0 if failures==0 else 1)
