extends SceneTree
## Actual input events, menu layout and scene routing, no fabricated state.
var checks:=0
var failures:=0
var nav:Node
var hub:TireModeHub
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func click_at(pos:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=pos;m.global_position=pos;root.push_input(m,true)
	await process_frame
	var hover:=root.gui_get_hovered_control()
	print("MOUSE HOVER ",pos," ",str(hover.get_path()) if is_instance_valid(hover) else "none")
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true)
		await process_frame
func click(ctrl:Control)->void:await click_at(ctrl.get_global_rect().get_center())
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.pressed=pressed;root.push_input(e,true)
		await process_frame
func wheel_down()->void:
	var pos:=hub.scroll.get_global_rect().get_center()
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_WHEEL_DOWN;e.pressed=pressed;root.push_input(e,true)
		await process_frame
func layout(size_:Vector2i)->void:
	root.size=size_;root.content_scale_size=size_
	await frames(4)
	var screen:=Rect2(Vector2.ZERO,root.get_visible_rect().size)
	var hero_rect:=hub.hero.get_global_rect();var scroll_rect:=hub.scroll.get_global_rect();var back_rect:=hub.back_button.get_global_rect()
	print("HUB LAYOUT requested=",size_," actual=",screen.size," hero=",hero_rect," scroll=",scroll_rect," return=",back_rect," columns=",hub.section_grids.map(func(g):return g.columns))
	check(screen.grow(.5).encloses(scroll_rect) and screen.grow(.5).encloses(back_rect),"viewport-safe scroll and return at %s"%size_)
	check(hero_rect.size.y>=245 and hero_rect.size.x>screen.size.x*.65,"prominent career hero at %s"%size_)
	check(hub.cards.size()==12 and hub.scroll.get_v_scroll_bar().max_value>hub.scroll.get_v_scroll_bar().page,"all destinations accessible via real scroll at %s"%size_)
func click_destination(index:int)->void:
	var card:=hub.cards[index]
	hub.scroll.ensure_control_visible(card)
	await frames(5)
	var visible_rect:=card.get_global_rect().intersection(hub.scroll.get_global_rect())
	print("CLICK DESTINATION ",index," card=",card.get_global_rect()," visible=",visible_rect," scroll=",hub.scroll.scroll_vertical)
	var signal_counts:Dictionary={"down":0,"up":0,"pressed":0}
	card.button_down.connect(func():signal_counts.down+=1,CONNECT_ONE_SHOT)
	card.button_up.connect(func():signal_counts.up+=1,CONNECT_ONE_SHOT)
	card.pressed.connect(func():signal_counts.pressed+=1,CONNECT_ONE_SHOT)
	if visible_rect.has_area():await click_at(visible_rect.get_center())
	print("DESTINATION SIGNALS ",index," ",signal_counts," disabled=",card.disabled," focus=",card.has_focus())
func wait_scene(path:String)->bool:
	for i in 300:
		if is_instance_valid(current_scene) and current_scene.scene_file_path==path and not nav.pending_scene_change:return true
		await process_frame
	return false
func run()->void:
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	change_scene_to_file("res://scenes/descent_next_gen.tscn")
	await scene_changed
	await frames(3)
	nav=root.get_node("ModeNavigation");hub=nav.hub
	var original:=current_scene
	await click(nav.main_menu_button)
	await frames(4)
	check(nav.menu_open and paused and hub.visible and current_scene==original,"actual main-menu click pauses current career, preserves scene")
	check(hub.hero==hub.cards[0] and hub.artwork.size()==12,"career hero and all eleven independent illustrated mode cards")
	var loaded:=0
	var all_images:=true
	for entry in hub.artwork:
		if entry.rect.texture!=null:loaded+=1
		if not ResourceLoader.exists(entry.path):all_images=false
	print("MODE ART first open loaded=",loaded," / 12 all exist=",all_images)
	check(all_images and loaded>0 and loaded<12,"real image resources exist and only visible artwork loads on first open")
	for sz in [Vector2i(1600,900),Vector2i(1280,720),Vector2i(1280,800),Vector2i(1920,810)]:await layout(sz)
	await layout(Vector2i(1600,900))
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("reduce_motion",true,false)
	await frames(4)
	check(is_equal_approx(hub.hero_art.offset_left,-13.0) and is_equal_approx(hub.content.modulate.a,1.0),"reduced motion disables hero parallax and entrance fade")
	settings.set_value("reduce_motion",false,false)
	await click(hub.back_button)
	check(not nav.menu_open and not paused and current_scene==original,"actual Return to Game click resumes exact current scene")
	await key(KEY_F8)
	await frames(3)
	check(hub.cards[0].has_focus(),"keyboard lands on career hero")
	await key(KEY_TAB)
	check(hub.cards[11].has_focus(),"Tab reaches Free Exploration from hero in real GUI focus order")
	await key(KEY_TAB)
	check(hub.cards[1].has_focus(),"Second Tab reaches Avalanche in real GUI focus order")
	await click_destination(1)
	var avalanche_ok:=await wait_scene("res://scenes/avalanche.tscn")
	await frames(3)
	check(avalanche_ok and not paused,"actual illustrated Avalanche card click routes correctly")
	await click(nav.main_menu_button)
	await frames(4)
	for i in 12:await wheel_down()
	check(hub.scroll.scroll_vertical>0,"real mouse wheel scrolls destination list")
	hub.cards[10].grab_focus()
	await frames(4)
	check(hub.scroll.get_global_rect().intersects(hub.cards[10].get_global_rect()) and hub.cards[10].has_focus(),"focus follows last destination through scroll")
	await click_destination(10)
	var speed_ok:=await wait_scene("res://scenes/speed_demon.tscn")
	await frames(3)
	print("SPEED CLICK result=",current_scene.scene_file_path," menu=",nav.menu_open," paused=",paused)
	check(speed_ok and not paused,"actual last Speed Demon card click routes correctly")
	await click(nav.main_menu_button)
	await frames(4)
	await click_destination(0)
	var career_ok:=await wait_scene("res://scenes/descent_next_gen.tscn")
	await frames(2)
	check(career_ok and not paused,"actual hero click returns to correct next-gen Career route")
	print("PREMIUM MODE HUB QA %d assertions, %d failures"%[checks,failures])
	quit(failures)
