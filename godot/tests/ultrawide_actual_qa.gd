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
	for i in 8:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var pixels:=Vector2i.ZERO
	if image!=null:pixels=image.get_size()
	check(image!=null and not image.is_empty() and image.save_png(output.path_join(label+".png"))==OK,"actual native render "+label)
	var window:=DisplayServer.window_get_size()
	check(OS.execute("import",["-window","root",output.path_join(label+"-physical.png")],[],true)==0,"actual physical X11 screen "+label)
	print("ULTRA_FRAME ",JSON.stringify({"label":label,"pixels":[pixels.x,pixels.y],"viewport":xy(root.get_visible_rect().size),"window":[window.x,window.y]}))
	RenderingServer.render_loop_enabled=false
	RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	paused=was_paused
func camera_witness(cam:Camera3D)->Dictionary:
	var center:=root.get_visible_rect().size*.5
	var mid:=cam.project_ray_normal(center)
	var up:=cam.project_ray_normal(center+Vector2(0,-90))
	var left:=cam.project_ray_normal(center+Vector2(-90,0))
	return {"center":xyz(mid),"vertical_sample_deg":rad_to_deg(mid.angle_to(up)),"horizontal_sample_deg":rad_to_deg(mid.angle_to(left)),"fov":cam.fov,"keep_aspect":cam.keep_aspect,"position":xyz(cam.global_position)}
func descent_witness(g:Node3D,label:String)->void:
	print("ULTRA_DESCENT ",JSON.stringify({"label":label,"tick":g.tick,"state":g.state,"power":g.power_slider.value,"aim":g.aim_slider.value,"position":xyz(g.tire.global_position),"spin":xyz(g.tire.angular_velocity),"velocity":xyz(g.tire.linear_velocity),"score":g.stage_score,"path":g.total_path,"camera":camera_witness(g.camera),"launch_rect":rect(g.launch_controls),"objective_rect":rect(g.objective_column),"viewport":xy(root.get_visible_rect().size)}))
func finish(save_before:String)->void:
	var save_after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(save_before==save_after,"real career save unchanged")
	print("ULTRA_SUMMARY ",JSON.stringify({"checks":checks,"failures":failures,"candidate":expect_ultra,"save_preserved":save_before==save_after}))
	await frames(4)
	quit(0 if failures==0 else 1)
func wait_scene(path:String)->Node:
	for i in 1800:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.scene_file_path==path:return current_scene
	return null
func focus_enter(button:Button)->void:
	button.grab_focus();await key(KEY_ENTER)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--expect-ultra":expect_ultra=true
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(output)
	var save_before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false)
	RenderingServer.render_loop_enabled=false;RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	change_scene_to_file("res://scenes/descent_next_gen.tscn");await scene_changed;await ticks(30)
	var g:Node3D=current_scene
	g.career.read_only=true
	check(root.get_node("UltrawideReview").active==expect_ultra,"actual early autoload flag/negative wins")
	check(DisplayServer.window_get_size()==Vector2i(1680,720),"actual physical 1680x720 native window")
	var expected:=Vector2(2100 if expect_ultra else 1600,900)
	check(root.get_visible_rect().size.distance_to(expected)<1.1,"actual logical viewport width and unchanged height")
	check(g.state=="READY" and g.tire.freeze,"ordinary career ready")
	check(g.camera.keep_aspect==Camera3D.KEEP_HEIGHT,"existing camera preserves vertical projection")
	check(visible_inside(g.launch_controls) and visible_inside(g.power_slider) and visible_inside(g.aim_slider) and visible_inside(g.launch_button) and visible_inside(g.objective_column),"actual launch and objectives fit viewport")
	descent_witness(g,"ready");await snap("00-ready")
	await key(KEY_G)
	check(g.career_panel.visible,"real G opens garage")
	if g.career_panel.visible:
		var garage:Control=g.career_panel
		await frames(15)
		check(garage.tire_grid.columns==(3 if expect_ultra else 2),"real responsive garage columns")
		check(visible_inside(garage.catalog_scroll) and visible_inside(garage.hero_scroll) and visible_inside(garage.mode_picker) and visible_inside(garage.stage_picker) and visible_inside(garage.footer_controls),"real garage panels and footer fit")
		var before:int=garage.rows.find(root.gui_get_focus_owner())
		check(before>=0,"actual selected garage card owns keyboard focus")
		await key(KEY_RIGHT)
		var after:int=garage.rows.find(root.gui_get_focus_owner())
		check(before>=0 and after>=0 and after!=before,"actual keyboard arrow traverses garage cards")
		print("ULTRA_GARAGE ",JSON.stringify({"columns":garage.tire_grid.columns,"focus_before":before,"focus_after":after,"catalog":rect(garage.catalog_scroll),"hero":rect(garage.hero_scroll),"footer":rect(garage.footer_controls)}))
		await snap("01-garage")
		await key(KEY_ESCAPE)
		check(not garage.visible,"real Escape returns from garage")
	# Reset slider focus through actual input, not state assignment. Same logical
	# relative pointer motion is produced by identical physical pixels in both arms.
	g.power_slider.grab_focus();await key(KEY_HOME)
	check(g.power_slider.value==g.power_slider.min_value,"actual keyboard Home sets minimum")
	await key(KEY_RIGHT)
	check(g.power_slider.value>g.power_slider.min_value,"actual keyboard arrow adjusts power")
	g.power_slider.release_focus()
	var base_power:float=g.power_slider.value
	var base_aim:float=g.aim_slider.value
	var start:=root.get_visible_rect().size*Vector2(.5,.46)
	await mouse_to(start);await xdo(["mousedown","1"])
	check(g.dragging and g.drag_start.distance_to(start)<2.,"real X11 pointer mapped to logical drag start")
	await mouse_to(start+Vector2(40,-30))
	var want_power:=snappedf(clampf(base_power+1.35,g.power_slider.min_value,g.power_slider.max_value),g.power_slider.step)
	var want_aim:=fposmod(base_aim+8.,360.) if g._radial_launch() else clampf(base_aim+8.,-180.,180.)
	check(absf(g.power_slider.value-want_power)<.11 and absf(g.aim_slider.value-want_aim)<.11,"identical physical drag produces exact expected power and aim")
	print("ULTRA_DRAG ",JSON.stringify({"power_before":base_power,"aim_before":base_aim,"power":g.power_slider.value,"aim":g.aim_slider.value,"start":xy(g.drag_start),"physical_start":[physical(start).x,physical(start).y]}))
	descent_witness(g,"drag")
	await xdo(["mouseup","1"])
	check(g.state=="RUNNING" and not g.tire.freeze,"real physical mouse release launches")
	for i in 1200:
		if g.tick>=48 or g.state!="RUNNING":break
		await physics_frame
	check(g.tick==48 and g.total_path>0.1 and g.tire.linear_velocity.length()>0.,"actual rolling at exact physics tick 48")
	descent_witness(g,"roll48");await snap("02-rolling")
	var nav:=root.get_node("ModeNavigation")
	await key(KEY_F8)
	check(nav.hub.visible and nav.hub.cards.size()>1,"real global mode hub")
	check(root.gui_get_focus_owner()==nav.hub.cards[0],"actual first mode gets keyboard focus")
	if not nav.hub.visible:await finish(save_before);return
	await snap("03-mode-hub")
	# Real Tab navigation, not direct mode selection.
	for i in 20:
		if nav.hub.cards[1].has_focus():break
		await key(KEY_TAB)
	check(nav.hub.cards[1].has_focus(),"actual Tab reaches Avalanche")
	if not nav.hub.cards[1].has_focus():await finish(save_before);return
	await key(KEY_ENTER)
	var storm:=await wait_scene("res://scenes/avalanche.tscn") as AvalancheGame
	if not storm:check(false,"actual Avalanche mode loaded");await finish(save_before);return
	await ticks(18)
	await frames(600)
	check(storm.phase=="PLANNING","actual Avalanche planning")
	check(visible_inside(storm.title_card) and visible_inside(storm.score_card) and visible_inside(storm.control_dock),"real Avalanche cards fully fit")
	check(not storm._hud_covers(root.get_visible_rect().size*Vector2(.5,.32)),"actual center terrain not obscured")
	await snap("04-storm-planning")
	var clear:Button
	for b in storm.planning_actions.get_children():
		if b is Button and b.text=="CLEAR":clear=b
	if not clear:check(false,"actual Clear button");await finish(save_before);return
	await focus_enter(clear);await ticks(8)
	check(storm.layout.is_empty(),"actual Clear button removes authored plan")
	var pick:=Vector2.INF
	var site:=Vector2.INF
	# Same center-relative logical samples in both canvas sizes. Real world ray,
	# and a real X11 public pointer selects the registered site.
	var center:=root.get_visible_rect().size*.5
	for dy in [-150.,-90.,0.,90.,150.]:
		for dx in [0.,-180.,180.,-300.,300.]:
			var p:=center+Vector2(dx,dy)
			if storm._hud_covers(p):continue
			var candidate:=storm._pointer_site(p)
			if candidate.is_finite() and storm._valid_site(candidate,storm.brush):
				pick=p;site=candidate;break
		if pick.is_finite():break
	check(pick.is_finite(),"actual visible valid terrain pointer ray")
	if pick.is_finite():
		var count:=storm.layout.size()
		await pointer_click(pick)
		check(storm.layout.size()==count+1,"actual physical pointer adds obstacle")
		if storm.layout.size()==count+1:
			var last:Dictionary=storm.layout.back()
			check(Vector2(last.x,last.z).distance_to(site)<.01,"actual obstacle position matches real terrain ray")
			print("ULTRA_STORM ",JSON.stringify({"ray":xy(site),"placed":[last.x,last.z],"center_offset":xy(pick-center),"camera":camera_witness(storm.camera),"title":rect(storm.title_card),"score":rect(storm.score_card),"dock":rect(storm.control_dock)}))
		await snap("05-storm-pointer")
	var example:Button
	var preview:Button
	for b in storm.planning_actions.get_children():
		if b is Button and b.text=="EXAMPLE":example=b
		if b is Button and b.text=="PREVIEW 5":preview=b
	if example and preview:
		await focus_enter(example);await ticks(10)
		check(storm.layout.size()>0,"actual Example button places authored plan")
		await focus_enter(preview)
		for i in 1500:
			if storm.released>0 and storm.preview_mode:break
			await physics_frame
		check(storm.released>0 and storm.preview_mode,"actual preview releases real tires")
		await snap("06-storm-preview")
		var camera_before:=storm.camera_mode
		await key(KEY_C)
		check(storm.camera_mode!=camera_before,"actual C changes Avalanche camera")
	else:check(false,"actual Example and Preview controls")
	await key(KEY_F8)
	check(nav.hub.visible and nav.hub.cards[0].has_focus(),"real mode menu returns focus")
	if nav.hub.visible:
		await key(KEY_ENTER)
		var returned:=await wait_scene("res://scenes/descent_next_gen.tscn")
		check(returned!=null,"real return to career scene")
	await finish(save_before)
