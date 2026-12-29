extends SceneTree
## Actual Settings layout in genuine touch profile. No direct signal, hidden
## clicks, forced scroll or quality/persistence mutation beyond actual input.
var checks:=0
var failures:=0
var dims:=Vector2i(1280,720)
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:=4)->void:
	for i in n:await process_frame
func touch(p:Vector2,index:int,pressed:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.position=p;e.index=index;e.pressed=pressed
	root.push_input(e,true)
	await frames(2)
func drag(p:Vector2,index:int,relative:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.position=p;e.index=index;e.relative=relative
	root.push_input(e,true)
	await frames(2)
func visible(c:Control)->Rect2:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return Rect2()
	var area:=c.get_global_rect().intersection(root.get_visible_rect())
	var parent:=c.get_parent()
	while is_instance_valid(parent):
		if parent is Control and (parent.clip_contents or parent is ScrollContainer):area=area.intersection(parent.get_global_rect())
		parent=parent.get_parent()
	return area
func safe(c:Control)->bool:
	var area:=visible(c)
	return area.size.x>=44 and area.size.y>=44
func full(c:Control)->bool:
	return safe(c) and visible(c).is_equal_approx(c.get_global_rect())
func reveal(c:Control)->bool:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return false
	var parent:=c.get_parent()
	var scroll:ScrollContainer
	while is_instance_valid(parent):
		if parent is ScrollContainer:scroll=parent;break
		parent=parent.get_parent()
	for i in 30:
		if safe(c):return true
		if not is_instance_valid(scroll):return false
		var r:=visible(scroll)
		if r.size.y<80:return false
		var sign_y:=1.0 if c.get_global_rect().get_center().y<r.get_center().y else -1.0
		var p:=r.get_center()-Vector2(0,sign_y*r.size.y*.30)
		var q:=r.get_center()+Vector2(0,sign_y*r.size.y*.30)
		var before:=scroll.scroll_vertical
		await touch(p,8,true);await drag(q,8,q-p);await touch(q,8,false)
		print("SETTINGS RAW SCROLL ",before," -> ",scroll.scroll_vertical," target ",c.name," visible ",visible(c))
		if scroll.scroll_vertical==before:return false
	return safe(c)
func tap(c:Control)->bool:
	if not await reveal(c):
		check(false,"actual reachable touch target "+str(c.name if is_instance_valid(c) else "missing"));return false
	var r:=visible(c)
	print("SETTINGS TOUCH ",c.name," actual ",c.get_global_rect()," clipped ",r)
	await touch(r.get_center(),0,true);await touch(r.get_center(),0,false);return true
func button(node:Node,caption:String)->Button:
	if not is_instance_valid(node):return null
	for child in node.get_children():
		if child is Button and child.text==caption:return child
		var result:=button(child,caption)
		if is_instance_valid(result):return result
	return null
func config_hash()->String:
	return FileAccess.get_sha256("user://tirechaos-settings.cfg") if FileAccess.file_exists("user://tirechaos-settings.cfg") else "absent"
func unchanged_master(settings:Variant,master:Slider,value:float,hash:String)->bool:
	return is_equal_approx(settings.values.master,value) and is_equal_approx(master.value,value) and config_hash()==hash
func visible_focus_ring(settings:Variant)->bool:
	var tabs:Array[Button]=settings.touch_experimental_tabs
	if tabs.is_empty():return false
	var expected:=tabs.size()+2
	for item in settings.experimental_controls.values():
		if not item.disabled and item.is_visible_in_tree():expected+=1
	var visited:Dictionary={}
	var current:Control=tabs[0]
	for i in expected:
		if not is_instance_valid(current) or not current.is_visible_in_tree() or visited.has(current.get_instance_id()):return false
		visited[current.get_instance_id()]=true
		current=current.get_node_or_null(current.focus_next) as Control
	if current!=tabs[0]:return false
	for i in tabs.size():
		if tabs[i].get_node_or_null(tabs[i].focus_neighbor_right)!=tabs[(i+1)%tabs.size()]:return false
		if tabs[i].get_node_or_null(tabs[i].focus_neighbor_left)!=tabs[posmod(i-1,tabs.size())]:return false
	return true
func run()->void:
	if OS.get_environment("TOUCH_JOURNEY_ISOLATED")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		check(false,"explicit isolated QA profile required");finish();return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--touch-qa-size="):
			var parts:=arg.trim_prefix("--touch-qa-size=").split("x")
			if parts.size()==2:dims=Vector2i(int(parts[0]),int(parts[1]))
	root.content_scale_size=dims;root.size=dims
	await frames(6)
	check(root.get_visible_rect().size==Vector2(dims),"actual logical dimensions")
	var active:=ExperimentalFeatures.runtime_requested(&"touch_first_controls")
	var settings:Variant=root.get_node("PlayerSettings")
	check(is_instance_valid(settings.touch_settings_scroll)==active,"touch sizing/reflow exists only opted-in")
	if not active:
		check(not is_instance_valid(settings.touch_settings_card) and settings.touch_experimental_tabs.is_empty(),"ordinary/negative original card and feature list unchanged")
		finish();return
	var nav:Variant=root.get_node("ModeNavigation")
	var err:=change_scene_to_file("res://scenes/tire_bowling.tscn")
	check(err==OK,"actual public Bowling entry")
	if err!=OK:finish();return
	await scene_changed
	await frames(7)
	var id:int=current_scene.get_instance_id()
	var review:Variant=nav.touch_review
	if not await tap(review.get_node_or_null("TouchActionToggle")):finish();return
	var sheet:Control=review.get_node_or_null("TouchActionsSheet")
	if not await tap(button(sheet,"SETTINGS")):finish();return
	check(settings.panel.visible and paused,"actual Settings pauses same mode")
	check(full(settings.return_button),"original fixed Return target entirely visible")
	check(settings.return_button.get_signal_connection_list("pressed").size()==1,"same original Return callback exactly once")
	var return_id:int=settings.return_button.get_instance_id()
	var old_quality:int=settings.values.quality
	var master:Slider=settings.controls["master"]
	var before:float=settings.values.master
	if not await reveal(master):check(false,"actual master volume reachable");finish();return
	var scroll:ScrollContainer=settings.touch_settings_scroll
	var bar:=scroll.get_v_scroll_bar()
	if bar.max_value>bar.page+.1:
		var clipped:=visible(master)
		var vertical:=clipped.get_center()
		var old_scroll:=scroll.scroll_vertical
		var previous_hash:=config_hash()
		var scroll_direction:float=-1.0 if float(scroll.scroll_vertical)<bar.max_value-bar.page-20.0 else 1.0
		var end:=vertical+Vector2(0,32.0*scroll_direction)
		await touch(vertical,3,true)
		check(unchanged_master(settings,master,before,previous_hash),"vertical slider press changes neither original value nor disk")
		await drag(end,3,end-vertical)
		check(unchanged_master(settings,master,before,previous_hash),"dominant vertical slider drag no transient value or disk mutation")
		await touch(end,3,false)
		check(unchanged_master(settings,master,before,previous_hash) and scroll.scroll_vertical!=old_scroll,"actual vertical slider swipe moves ScrollContainer without changing value or disk")
		print("SETTINGS SLIDER VERTICAL ",old_scroll,"->",scroll.scroll_vertical," value ",before," hash ",previous_hash)
	else:
		check(bar.max_value<=bar.page+.1,"actual viewport has no vertical scroll capacity; direct slider behavior retained")
	if not await reveal(master):check(false,"master reachable again through actual scrolling");finish();return
	var r:=visible(master)
	var p:=r.position+Vector2(r.size.x*(.75 if before>.5 else .25),r.size.y*.5)
	var horizontal_end:=r.position+Vector2(r.size.x*(.25 if before>.5 else .75),r.size.y*.5)
	await touch(p,4,true);await drag(horizontal_end,4,horizontal_end-p);await touch(horizontal_end,4,false)
	check(absf(settings.values.master-before)>.01 and is_equal_approx(settings.values.master,master.value),"actual visible original master changes via dominant horizontal ScreenDrag")
	var prior_tap:float=settings.values.master
	var tap_at:=r.position+Vector2(r.size.x*(.25 if prior_tap>.5 else .75),r.size.y*.5)
	await touch(tap_at,0,true);await touch(tap_at,0,false)
	check(absf(settings.values.master-prior_tap)>.01 and is_equal_approx(settings.values.master,master.value),"actual ordinary slider tap-release changes original value")
	var quality:OptionButton=settings.controls["quality"]
	if not await tap(quality):finish();return
	var choice:Control=review.get_node_or_null("TouchChoiceSheet")
	if not await tap(button(choice,"✓  "+quality.get_item_text(quality.selected))):finish();return
	check(settings.values.quality==old_quality,"actual current visual quality unchanged, no renderer reduction")
	if not await tap(settings.experimental_button):finish();return
	check(settings.experimental_visible and settings.experimental_column.visible,"actual Experimental page opens from real scrolled controls")
	check(full(settings.experimental_back),"original fixed Experimental Back entirely visible")
	var touch_toggle:Control=settings.experimental_controls["touch_first_controls"]
	var snapshot:Dictionary=settings.experimental_values.duplicate(true)
	var category_hash:=config_hash()
	var all_ids:Dictionary={}
	for key in settings.experimental_controls:all_ids[key]=settings.experimental_controls[key].get_instance_id()
	var tabs:Array[Button]=settings.touch_experimental_tabs
	check(tabs.size()==4 and all_ids.size()==ExperimentalFeatures.definitions().size(),"actual four category chips retain every original feature")
	if tabs.size()!=4:finish();return
	var all_safe:=true
	for chip in tabs:all_safe=all_safe and full(chip)
	check(all_safe,"all four actual visible category chips have unclipped >=44 logical targets")
	var targets:=["surveyed_cinema_lighting","surface_fx_textured","proton_scatter_bake","touch_first_controls"]
	for i in [1,2,0,3]:
		if not await tap(tabs[i]):finish();return
		var active_key:String=targets[[1,2,0,3].find(i)]
		var original:Control=settings.experimental_controls[active_key]
		var active_count:=0
		for row in settings.experimental_controls.values():active_count+=int(row.is_visible_in_tree())
		check(settings.touch_experimental_category==i and tabs[i].button_pressed and original.is_visible_in_tree() and original.get_instance_id()==all_ids[active_key] and active_count==settings.touch_experimental_groups[i].size(),"real category chip "+tabs[i].text+" shows its original feature controls")
		check(visible_focus_ring(settings),"actual focus paths only contain visible enabled options and original footer, chip horizontal neighbors")
	check(safe(touch_toggle) and touch_toggle.disabled and full(settings.experimental_back),"actual locked Touch row reachable immediately after visible TOUCH chip; Back remains fixed")
	check(settings.experimental_values==snapshot and config_hash()==category_hash,"actual category navigation has no settings/persistence effect")

	if not await tap(settings.experimental_back):finish();return
	check(not settings.experimental_visible and settings.settings_column.visible and settings.experimental_values==snapshot,"actual feature Back returns without modifying stored preferences")
	check(settings.return_button.get_instance_id()==return_id and full(settings.return_button),"same original Return identity and fully visible")
	if not await tap(settings.return_button):finish();return
	check(not settings.panel.visible and not paused and current_scene.get_instance_id()==id,"actual original Return resumes same mode")
	finish()
func finish()->void:
	print("TOUCH SETTINGS LAYOUT QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
