extends SceneTree
# QA-only: native real X11 pointer, keyboard focus/menus, actual launch and real render.
# No unlock injection, direct physics/camera writes, fabricated scores or screenshot resizing.
var checks:=0
var failures:=0
var expect_ultra:=false
var output:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:int)->void:
	for i in n:await process_frame
func ticks(n:int)->void:
	for i in n:await physics_frame
func key(code:Key)->void:
	var press:=InputEventKey.new();press.keycode=code;press.physical_keycode=code;press.pressed=true
	Input.parse_input_event(press);await frames(2)
	var release:=InputEventKey.new();release.keycode=code;release.physical_keycode=code;release.pressed=false
	Input.parse_input_event(release);await frames(4)
func rect(c:Control)->Array:
	var r:=c.get_global_rect();return [r.position.x,r.position.y,r.size.x,r.size.y]
func visible_inside(c:Control)->bool:
	return is_instance_valid(c) and c.is_visible_in_tree() and root.get_visible_rect().grow(2.).encloses(c.get_global_rect())
func xy(v:Vector2)->Array:return [v.x,v.y]
func xyz(v:Vector3)->Array:return [v.x,v.y,v.z]
func xdo(args:PackedStringArray)->void:
	check(OS.execute("xdotool",args,[],true)==0,"actual X11 input "+" ".join(args))
	await frames(5)
func physical(p:Vector2)->Vector2i:
	var window:=Vector2(DisplayServer.window_get_size())
	var view:=root.get_visible_rect().size
	var scale:=minf(window.x/view.x,window.y/view.y)
	return DisplayServer.window_get_position()+Vector2i(((window-view*scale)*.5+p*scale).round())
func mouse_to(p:Vector2)->void:
	var q:=physical(p)
	await xdo(["mousemove",str(q.x),str(q.y)])
func pointer_click(p:Vector2,button:=1)->void:
	await mouse_to(p);await xdo(["click",str(button)])
func snap(label:String)->void:
	if output.is_empty():return
	var was_paused:=paused
	paused=true
	RenderingServer.viewport_set_active(root.get_viewport_rid(),true)
	RenderingServer.render_loop_enabled=true
	for i in 4:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var pixels:=Vector2i.ZERO
	if image!=null:pixels=image.get_size()
	check(image!=null and not image.is_empty() and image.save_png(output.path_join(label+".png"))==OK,"actual native UI render "+label)
	var window:=DisplayServer.window_get_size()
	check(OS.execute("import",["-window","root",output.path_join(label+"-physical.png")],[],true)==0,"actual physical X11 screen "+label)
	print("ULTRA_FRAME ",JSON.stringify({"label":label,"pixels":[pixels.x,pixels.y],"viewport":xy(root.get_visible_rect().size),"window":[window.x,window.y]}))
	RenderingServer.render_loop_enabled=false
	RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	paused=was_paused
func hero_witness(nav:Node,label:String)->void:
	var hub=nav.hub
	var hero:Button=hub.hero
	var art:TextureRect=hub.hero_art
	var view:=root.get_visible_rect().size
	var source:=art.texture.get_size() if art.texture!=null else Vector2.ZERO
	var crop_h:=minf(source.y,source.x*art.size.y/maxf(art.size.x,1.))
	var top:=(source.y-crop_h)*.5
	var wide:=expect_ultra and view.x>1601.
	check(hub.visible and hero.has_focus(),"actual mode hero owns keyboard focus "+label)
	check(visible_inside(hero) and visible_inside(hub.hero_inner) and visible_inside(hub.hero_cta),"actual hero title/CTA fit "+label)
	check(source==Vector2(1280,356),"actual unchanged career hero image source "+label)
	check((art.anchor_left>.20 and art.anchor_left<.40 and top<62.) if wide else absf(art.anchor_left)<.00001,"actual hero framing and legacy fallback "+label)
	print("MAP_HERO ",JSON.stringify({"label":label,"viewport":xy(view),"window":[DisplayServer.window_get_size().x,DisplayServer.window_get_size().y],"hero":rect(hero),"art":rect(art),"anchor_left":art.anchor_left,"source":xy(source),"visible_source_y":[top,source.y-top],"cta":rect(hub.hero_cta),"title":rect(hub.hero_title),"focus":0}))
func choose(nav:Node,index:int)->bool:
	if not nav.hub.visible:await key(KEY_F8)
	check(nav.hub.visible,"public F8 opens global hub")
	if not nav.hub.visible:return false
	for i in 15:
		if nav.hub.cards[index].has_focus():break
		await key(KEY_TAB)
	check(nav.hub.cards[index].has_focus(),"actual Tab focus mode "+str(index))
	if not nav.hub.cards[index].has_focus():return false
	await key(KEY_ENTER)
	return true
func wait_scene(path:String)->Node:
	for i in 1800:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.scene_file_path==path:return current_scene
	return null
func focus_enter(button:Button)->void:
	button.grab_focus();await key(KEY_ENTER)
func record_controls(scene:Node,label:String,keys:Array)->void:
	var controls:Dictionary={}
	for k in keys:
		var c:Variant=scene.get(k)
		if is_instance_valid(c) and c is Control:
			controls[k]={"rect":rect(c),"visible":c.is_visible_in_tree(),"inside":visible_inside(c)}
			if c.is_visible_in_tree():check(visible_inside(c),"actual visible control fits "+label+" / "+k)
	print("MAP_SURFACE ",JSON.stringify({"label":label,"scene":scene.scene_file_path,"viewport":xy(root.get_visible_rect().size),"controls":controls}))
func finish(save_before:String)->void:
	var save_after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(save_before==save_after,"real career save unchanged")
	print("MAP_SUMMARY ",JSON.stringify({"checks":checks,"failures":failures,"candidate":expect_ultra,"save_preserved":save_before==save_after}))
	await frames(4)
	quit(0 if failures==0 else 1)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--expect-ultra":expect_ultra=true
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(output)
	var save_before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	RenderingServer.render_loop_enabled=false;RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	change_scene_to_file("res://scenes/descent_next_gen.tscn");await scene_changed;await ticks(30)
	var g:Node3D=current_scene
	g.career.read_only=true
	check(root.get_node("UltrawideReview").active==expect_ultra,"actual early flag and negative precedence")
	check(DisplayServer.window_get_size()==Vector2i(1680,720),"actual physical 1680x720 native window")
	check(root.get_visible_rect().size.distance_to(Vector2(2100 if expect_ultra else 1600,900))<1.1,"actual expected viewport scale")
	var nav:=root.get_node("ModeNavigation")
	await key(KEY_F8);await frames(12)
	hero_witness(nav,"wide")
	await snap("00-hero-wide")
	if not expect_ultra:
		await key(KEY_ESCAPE)
		check(not nav.hub.visible,"actual Escape exits legacy hero");await finish(save_before);return
	# Actual runtime window resize, not changing authored camera or image.
	DisplayServer.window_set_size(Vector2i(1280,720));await frames(30)
	check(DisplayServer.window_get_size()==Vector2i(1280,720) and root.get_visible_rect().size.distance_to(Vector2(1600,900))<1.1,"actual normal window and exact 16:9 canvas restored")
	hero_witness(nav,"normal");await snap("01-hero-normal")
	DisplayServer.window_set_size(Vector2i(1680,720));await frames(30)
	check(DisplayServer.window_get_size()==Vector2i(1680,720) and root.get_visible_rect().size.distance_to(Vector2(2100,900))<1.1,"actual wide window restored")
	hero_witness(nav,"wide-restored")
	# Show lower hub rows by real focus/scroll, not changing the card data.
	for i in 15:
		if nav.hub.cards[10].has_focus():break
		await key(KEY_TAB)
	check(nav.hub.cards[10].has_focus(),"real focus reaches last mode card")
	await frames(12);await snap("02-hub-lower")
	await key(KEY_ESCAPE);check(not nav.hub.visible,"actual Escape returns to descent")
	record_controls(g,"descent",["launch_controls","launch_button","power_slider","aim_slider","objective_column"]);await snap("03-descent-ready")
	await key(KEY_ESCAPE)
	check(nav.pause_panel.visible,"actual Escape opens public pause panel")
	await snap("04-pause-menu");await key(KEY_ESCAPE)
	await key(KEY_F12)
	var settings:=root.get_node("PlayerSettings")
	check(settings.panel.visible,"actual F12 opens settings")
	await snap("05-settings");await key(KEY_F12);check(not settings.panel.visible,"actual F12 closes settings")
	await key(KEY_G)
	if not g.career_panel.visible:check(false,"actual G garage opened");await finish(save_before);return
	var garage:Control=g.career_panel
	await frames(15)
	check(garage.tire_grid.columns==3,"actual 3-column wide garage")
	check(visible_inside(garage.catalog_scroll) and visible_inside(garage.hero_scroll) and visible_inside(garage.footer_controls),"actual garage fields inside")
	await snap("06-garage-style")
	await key(KEY_RIGHT)
	check(garage.rows[1].has_focus(),"actual keyboard next tire card")
	await key(KEY_ENTER)
	check(garage.inspected==1,"actual Enter inspects locked adult tire without equipping")
	await snap("07-garage-inspect")
	for i in [1,2]:
		await focus_enter(garage.preview_tabs[i]);await frames(10)
		check(garage.active_preview_tab==i,"actual garage tab button "+str(i))
		await snap("08-garage-fitting" if i==1 else "09-garage-specs")
	await key(KEY_ESCAPE);check(not garage.visible,"actual return from Garage")
	# Every public mode is reached from actual F8/Tab/Enter. No direct scene
	# selection, simulated impacts or artificial screenshots.
	var modes:=[
		[11,"descent_explore","10-atlas",["launch_controls","launch_button"]],
		[1,"avalanche","14-avalanche",["title_card","score_card","control_dock"]],
		[4,"chaos_creator","15-creator",["editor_panel","launch_button"]],
		[5,"tire_lab","16-tutorial",["launch_button","metrics_label"]],
		[2,"tire_bowling","17-bowling",["dock_panel","shot_button","power_slider"]],
		[3,"tire_curling","18-curling",["dock_panel","shot_button","power_slider"]],
		[7,"ring_toss","19-ring-toss",["trial_controls","launch_button","power_slider"]],
		[8,"tire_golf","20-golf",["trial_controls","launch_button","power_slider"]],
		[6,"dizzy_derby","21-dizzy-derby",["trial_controls","launch_button","power_slider"]],
		[9,"avalanche_artist","22-avalanche-artist",["trial_controls","launch_button","power_slider"]],
		[10,"speed_demon","23-speed-demon",["trial_controls","launch_button","power_slider"]]
	]
	for row in modes:
		var selected:bool=await choose(nav,int(row[0]))
		if not selected:await finish(save_before);return
		var loaded:=await wait_scene("res://scenes/"+str(row[1])+".tscn")
		if loaded==null:check(false,"actual mode scene "+str(row[1]));await finish(save_before);return
		await frames(60)
		check(root.get_visible_rect().size.distance_to(Vector2(2100,900))<1.1,"actual wide viewport in "+str(row[1]))
		if int(row[0])==11:
			var atlas:Control=loaded.exploration_panel
			await frames(20)
			check(atlas.visible and visible_inside(atlas.map) and visible_inside(atlas.cancel_button),"actual free exploration Atlas/map controls")
			await snap(str(row[2]))
			await focus_enter(atlas.stage_picker.open_button);await frames(8)
			check(is_instance_valid(atlas.choice_overlay),"actual mountain picker")
			await snap("11-atlas-mountains");await key(KEY_ESCAPE)
			await focus_enter(atlas.tire_picker.open_button);await frames(8)
			check(is_instance_valid(atlas.choice_overlay),"actual tire picker")
			await snap("12-atlas-tires");await key(KEY_ESCAPE);await key(KEY_ESCAPE)
			check(not atlas.visible,"actual Atlas returns to world")
			record_controls(loaded,"exploration-ready",row[3]);await snap("13-exploration-ready")
		else:
			record_controls(loaded,str(row[2]),row[3]);await snap(str(row[2]))
	var selected_career:bool=await choose(nav,0)
	if not selected_career:await finish(save_before);return
	var returned:=await wait_scene("res://scenes/descent_next_gen.tscn")
	check(returned!=null and returned.state=="READY","actual return to career ready after all modes")
	await finish(save_before)
